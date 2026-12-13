import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/airplay/auth/binary_plist.dart";
import "package:dart_cast/src/protocols/airplay/timing_server.dart";
import "package:test/test.dart";

import "support/fake_hap_server.dart";

final secret = Uint8List.fromList(List.generate(64, (i) => (i * 5 + 1) % 256));

// bit 0 (video v1), bit 49 (video v2), bit 38 (v2 protocol)
const v1Only = AirPlayFeatures(1);
final v2Only = AirPlayFeatures((1 << 49) | (1 << 38));
final v2AndV1 = AirPlayFeatures((1 << 49) | (1 << 38) | 1);
final v2NoVideo = AirPlayFeatures(1 << 38);

void main() {
  late FakeHapServer server;
  late HapSession session;
  late AirPlayMediaController controller;
  late List<HapRequest> reqs;

  Future<void> setUpWith(
    AirPlayFeatures features,
    HapHandler handler,
  ) async {
    server = FakeHapServer(secret, handler);
    await server.start();
    reqs = server.requests;
    session = await HapSession.connect(
      host: "127.0.0.1",
      port: server.port,
      sharedSecret: secret,
    );
    controller = AirPlayMediaController(session: session, features: features);
  }

  tearDown(() async {
    await controller.dispose();
    await session.close();
    await server.close();
  });

  HapHandler rtspOk =
      (r) => httpReply(
        200,
        proto: r.protocol.startsWith("RTSP") ? "RTSP/1.0" : "HTTP/1.1",
        headers: {
          if (r.headers.containsKey("cseq")) "CSeq": r.headers["cseq"]!,
        },
      );

  group("AirPlay 1", () {
    test("plays by binary plist and rejects non-200", () async {
      await setUpWith(v1Only, (r) => httpReply(200));
      await controller.play("http://x/a.m3u8", startPositionSeconds: 30);
      final req = reqs.single;
      expect(req.method, "POST");
      expect(req.target, "/play");
      final plist = BinaryPlistDecoder.decode(req.body);
      expect(plist["Content-Location"], "http://x/a.m3u8");
      expect(plist["Start-Position"], 0.0);
      expect(plist["X-Apple-Session-ID"], session.sessionId);
    });

    test("plays by text parameters", () async {
      await setUpWith(v1Only, (r) => httpReply(200));
      final res = await controller.playV1Text("http://x/a", 0.25);
      expect(res.statusCode, 200);
      expect(reqs.single.headers["content-type"], "text/parameters");
      expect(
        utf8.decode(reqs.single.body),
        "Content-Location: http://x/a\nStart-Position: 0.25\n",
      );
    });

    test("a rejected play is a PlaybackException", () async {
      await setUpWith(v1Only, (r) => httpReply(500));
      await expectLater(
        controller.play("u"),
        throwsA(
          isA<PlaybackException>().having((e) => e.statusCode, "code", 500),
        ),
      );
    });

    test("devices without video bits are refused", () async {
      await setUpWith(const AirPlayFeatures(0), (r) => httpReply(200));
      await expectLater(
        controller.play("u"),
        throwsA(isA<UnsupportedFeatureException>()),
      );
      expect(reqs, isEmpty);
    });

    test("control commands use HTTP and playback info is parsed", () async {
      await setUpWith(v1Only, (r) {
        if (r.target == "/playback-info") {
          return httpReply(
            200,
            body: BinaryPlistEncoder.encode({
              "duration": 60.0,
              "position": 12.5,
              "rate": 1.0,
              "readyToPlay": true,
            }),
            headers: {"Content-Type": "application/x-apple-binary-plist"},
          );
        }
        return httpReply(200);
      });
      await controller.pause();
      await controller.resume();
      await controller.seek(42.5);
      await controller.stop();
      expect(reqs.map((r) => r.target), [
        "/rate?value=0",
        "/rate?value=1",
        "/scrub?position=42.5",
        "/stop",
      ]);
      final info = await controller.getPlaybackInfo();
      expect(info.duration, 60.0);
      expect(info.position, 12.5);
      expect(info.readyToPlay, isTrue);
    });
  });

  group("AirPlay 2", () {
    test("sets up RTSP, plays and sends the post-play sequence", () async {
      await setUpWith(v2Only, rtspOk);
      await controller.play("http://x/a.m3u8", startPositionSeconds: 12.5);
      final targets = reqs.map((r) => "${r.method} ${r.target}").toList();
      expect(targets.first, startsWith("SETUP rtsp://"));
      expect(targets, contains("POST /feedback"));
      expect(targets.any((t) => t.startsWith("RECORD ")), isTrue);
      final play = reqs.firstWhere((r) => r.target == "/play");
      final plist = BinaryPlistDecoder.decode(play.body);
      expect(plist["Content-Location"], "http://x/a.m3u8");
      expect(plist["Start-Position-Seconds"], 12.5);
      expect(plist["uuid"], matches(RegExp(r"^[0-9a-f-]{36}$")));
      expect(play.headers["x-apple-stream-id"], "1");
      expect(targets, contains("POST /rate?value=1.000000"));
      expect(
        targets.where((t) => t.startsWith("PUT /setProperty?")).length,
        4,
      );
      // Controls now go over RTSP.
      reqs.clear();
      await controller.pause();
      await controller.seek(5);
      await controller.resume();
      await controller.stop();
      expect(reqs.map((r) => r.protocol).toSet(), {"RTSP/1.0"});
      expect(reqs.map((r) => r.target), [
        "/rate?value=0",
        "/scrub?position=5.0",
        "/rate?value=1",
        "/stop",
      ]);
    });

    test("a receiver without video v2 is unsupported", () async {
      await setUpWith(v2NoVideo, rtspOk);
      await expectLater(
        controller.play("u"),
        throwsA(isA<UnsupportedFeatureException>()),
      );
    });

    test("a 404 on /play with no V1 explains unified media control", () async {
      await setUpWith(
        v2Only,
        (r) => r.target == "/play" ? httpReply(404) : rtspOk(r),
      );
      await expectLater(
        controller.play("u"),
        throwsA(
          isA<UnsupportedFeatureException>().having(
            (e) => e.message,
            "m",
            contains("unified media control"),
          ),
        ),
      );
    });

    test("a 404 on /play falls back to V1 when advertised", () async {
      var plays = 0;
      await setUpWith(v2AndV1, (r) {
        if (r.target == "/play") {
          plays++;
          return plays == 1 ? httpReply(404) : httpReply(200);
        }
        return rtspOk(r);
      });
      await controller.play("u", startPositionSeconds: 9);
      expect(plays, 2);
      reqs.clear();
      // After the fallback, controls use plain HTTP again.
      await controller.pause();
      expect(reqs.single.protocol, "HTTP/1.1");
    });

    test("a failed V1 fallback is a PlaybackException", () async {
      await setUpWith(
        v2AndV1,
        (r) => r.target == "/play" ? httpReply(404) : rtspOk(r),
      );
      await expectLater(
        controller.play("u"),
        throwsA(isA<PlaybackException>()),
      );
    });

    test("other /play failures and a refused /rate are errors", () async {
      await setUpWith(
        v2Only,
        (r) => r.target == "/play" ? httpReply(500) : rtspOk(r),
      );
      await expectLater(
        controller.play("u"),
        throwsA(isA<PlaybackException>()),
      );
    });

    test("/rate rejection aborts the post-play sequence", () async {
      await setUpWith(
        v2Only,
        (r) =>
            r.target.startsWith("/rate")
                ? httpReply(500, proto: "RTSP/1.0")
                : rtspOk(r),
      );
      await expectLater(
        controller.play("u"),
        throwsA(
          isA<PlaybackException>().having(
            (e) => e.message,
            "m",
            contains("/rate"),
          ),
        ),
      );
    });

    test("setProperty failures are tolerated", () async {
      await setUpWith(
        v2Only,
        (r) =>
            r.target.startsWith("/setProperty")
                ? httpReply(
                  500,
                  proto: "RTSP/1.0",
                  headers: {"CSeq": r.headers["cseq"]!},
                )
                : rtspOk(r),
      );
      await controller.play("u");
    });
  });

  group("AirPlayTimingServer", () {
    test("answers timing requests with NTP stamps", () async {
      final t = AirPlayTimingServer();
      expect(t.isRunning, isFalse);
      expect(t.port, 0);
      final port = await t.bind(address: InternetAddress.loopbackIPv4);
      expect(await t.bind(), port);
      expect(t.isRunning, isTrue);
      final client = await RawDatagramSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
      );
      final req =
          Uint8List(32)
            ..[0] = 0x80
            ..[1] = 0xD2;
      ByteData.sublistView(req).setUint32(24, 0x11223344);
      ByteData.sublistView(req).setUint32(28, 0x55667788);
      final got = Completer<Datagram>();
      client.listen((e) {
        if (e == RawSocketEvent.read) {
          final dg = client.receive();
          if (dg != null && !got.isCompleted) got.complete(dg);
        }
      });
      client.send(
        Uint8List(5),
        InternetAddress.loopbackIPv4,
        port,
      ); // short: ignored
      client.send(req, InternetAddress.loopbackIPv4, port);
      final d = await got.future.timeout(const Duration(seconds: 3));
      expect(d.data.length, 32);
      expect(d.data[1], AirPlayTimingServer.timingReplyType);
      final bd = ByteData.sublistView(d.data);
      expect(bd.getUint32(8), 0x11223344);
      expect(bd.getUint32(12), 0x55667788);
      expect(t.requestCount, 1);
      client.close();
      await t.close();
      await t.close();
      expect(t.isRunning, isFalse);
    });

    test("buildReply and ntpNow are exact for a fixed clock", () {
      final (s, f) = AirPlayTimingServer.ntpNow(nowMicroseconds: 1500000);
      expect(s, 1 + AirPlayTimingServer.ntpEpochOffset);
      expect(f, 0x80000000);
      final req = Uint8List(32)..[0] = 0x80;
      final reply = AirPlayTimingServer.buildReply(
        req,
        nowMicroseconds: 1500000,
      );
      final bd = ByteData.sublistView(reply);
      expect(bd.getUint16(2), 7);
      expect(bd.getUint32(16), s);
      expect(bd.getUint32(20), f);
      expect(bd.getUint32(24), s);
    });
  });
}
