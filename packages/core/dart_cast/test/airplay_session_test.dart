import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/airplay/auth/binary_plist.dart";
import "package:test/test.dart";

import "support/fake_accessory.dart";
import "support/fake_airplay_device.dart";
import "support/fake_hap_server.dart";

const infoXml =
    "<plist><dict><key>model</key><string>AppleTV</string></dict></plist>";
String playbackXml({double rate = 1, bool ready = true, double pos = 4}) =>
    "<plist><dict><key>duration</key><real>100.0</real>"
    "<key>position</key><real>$pos</real><key>rate</key><real>$rate</real>"
    '<key>readyToPlay</key><${ready ? "true" : "false"}/></dict></plist>';

CastDevice deviceFor(FakeAirPlayDevice d, String features) => CastDevice(
  id: "ap",
  name: "Living Room",
  protocol: CastProtocol.airplay,
  address: InternetAddress.loopbackIPv4,
  port: d.port,
  metadata: {"features": features},
);

/// The exception is logged as it is, and the user named the device.
final needsPairing = isA<NeedsPairingException>().having(
  (error) => "$error",
  "text",
  isNot(contains("Living Room")),
);

const v1Features = "0x1";
// bits 38 (v2), 43 (system/transient pairing), 49 (video v2)
const v2Features = "0x0,0x20840";
// bits 38 and 49 without any pairing bit
const v2NoPairing = "0x0,0x20040";

HapHandler rtspOk({Map<String, List<int>> bodies = const {}}) => (r) {
  final rtsp = r.protocol.startsWith("RTSP");
  if (r.target == "/playback-info") {
    return httpReply(
      200,
      body: BinaryPlistEncoder.encode({
        "duration": 100.0,
        "position": 7.5,
        "rate": 1.0,
        "readyToPlay": true,
      }),
      headers: {"Content-Type": "application/x-apple-binary-plist"},
    );
  }
  return httpReply(
    200,
    proto: rtsp ? "RTSP/1.0" : "HTTP/1.1",
    headers: {if (r.headers.containsKey("cseq")) "CSeq": r.headers["cseq"]!},
  );
};

void main() {
  late FakeAirPlayDevice device;
  AirPlaySession? session;

  setUp(() async {
    device = FakeAirPlayDevice();
    await device.start();
  });

  tearDown(() async {
    try {
      await session?.disconnect();
    } catch (_) {}
    session?.dispose();
    session = null;
    await device.close();
  });

  PlainReply v1Plain(PlainRequest r) {
    switch (r.path) {
      case "/info":
        return PlainReply(200, body: utf8.encode(infoXml));
      case "/playback-info":
        return PlainReply(200, body: utf8.encode(playbackXml()));
      default:
        return PlainReply(200);
    }
  }

  const media = CastMedia(
    url: "http://127.0.0.1:1/video.mp4",
    type: CastMediaType.mp4,
    startPosition: Duration(seconds: 20),
  );

  group("AirPlay 1", () {
    setUp(() => device.plain = v1Plain);

    test("connects, plays, controls and disconnects over plain HTTP", () async {
      final s = session = AirPlaySession(deviceFor(device, v1Features));
      expect(s.client, isNull);
      await s.connect();
      expect(s.state, SessionState.connected);
      final states = <SessionState>[];
      s.stateStream.listen(states.add);
      await s.loadMedia(media);
      final paths =
          device.plainRequests.map((r) => "${r.method} ${r.path}").toList();
      expect(paths, contains("POST /play"));
      // AirPlay 1 has no absolute start, so a scrub follows /play.
      expect(paths, contains("POST /scrub?position=20.0"));
      // Polling reports position and duration.
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      expect(s.state, SessionState.playing);
      expect(s.position, const Duration(seconds: 4));
      expect(s.duration, const Duration(seconds: 100));
      await s.pause();
      expect(device.plainRequests.last.path, startsWith("/rate"));
      expect(s.state, SessionState.paused);
      await s.play();
      expect(s.state, SessionState.playing);
      await s.seek(const Duration(seconds: 33));
      expect(device.plainRequests.last.path, startsWith("/scrub"));
      await s.setVolume(.4);
      await s.stop();
      expect(s.state, SessionState.idle);
      await s.disconnect();
      expect(s.state, SessionState.disconnected);
      expect(s.client, isNull);
    });

    test("a concurrent loadMedia is ignored", () async {
      final s = session = AirPlaySession(deviceFor(device, v1Features));
      await s.connect();
      await Future.wait([s.loadMedia(media), s.loadMedia(media)]);
      expect(
        device.plainRequests.where((r) => r.path == "/play").length,
        1,
      );
    });

    test("a rejected /play returns the session to idle", () async {
      device.plain = (r) => r.path == "/play" ? PlainReply(500) : v1Plain(r);
      final s = session = AirPlaySession(deviceFor(device, v1Features));
      await s.connect();
      await expectLater(
        s.loadMedia(media),
        throwsA(isA<AirPlayClientException>()),
      );
      expect(s.state, SessionState.idle);
    });

    test("operations before connect are state errors", () async {
      final s = session = AirPlaySession(deviceFor(device, v1Features));
      await expectLater(s.play(), throwsStateError);
      await expectLater(s.pause(), throwsStateError);
      await expectLater(s.stop(), throwsStateError);
      await expectLater(s.seek(Duration.zero), throwsStateError);
      await expectLater(s.loadMedia(media), throwsStateError);
      await s.setSubtitle(null); // no media: no-op
    });

    test("polling reflects buffering, pause and receiver errors", () async {
      var body = playbackXml(ready: false);
      device.plain =
          (r) =>
              r.path == "/playback-info"
                  ? PlainReply(200, body: utf8.encode(body))
                  : v1Plain(r);
      final s = session = AirPlaySession(deviceFor(device, v1Features));
      await s.connect();
      await s.loadMedia(
        const CastMedia(
          url: "http://127.0.0.1:1/a.mp4",
          type: CastMediaType.mp4,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 1300));
      expect(s.state, SessionState.buffering);
      body = playbackXml(rate: 0);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(s.state, SessionState.paused);
      body =
          "<plist><dict><key>error</key><dict><key>code</key><integer>-5</integer>"
          "<key>domain</key><string>X</string></dict></dict></plist>";
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(s.state, SessionState.idle);
    });

    test("polling survives failed requests", () async {
      var fail = true;
      device.plain =
          (r) =>
              r.path == "/playback-info" && fail ? PlainReply(500) : v1Plain(r);
      final s = session = AirPlaySession(deviceFor(device, v1Features));
      await s.connect();
      await s.loadMedia(
        const CastMedia(
          url: "http://127.0.0.1:1/a.mp4",
          type: CastMediaType.mp4,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 1300));
      expect(s.state, SessionState.loading);
      fail = false;
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(s.state, SessionState.playing);
    });

    test("subtitles on HLS are wrapped in a master playlist", () async {
      final s = session = AirPlaySession(deviceFor(device, v1Features));
      await s.connect();
      const hls = CastMedia(
        url: "http://127.0.0.1:1/index.m3u8",
        type: CastMediaType.hls,
        subtitles: [
          CastSubtitle(
            url: "http://127.0.0.1:1/en.vtt",
            label: "English",
            language: "en",
            format: "vtt",
          ),
        ],
      );
      await s.loadMedia(hls);
      final play = device.plainRequests.lastWhere((r) => r.path == "/play");
      final url =
          RegExp(
            r"Content-Location: (\S+)",
          ).firstMatch(utf8.decode(play.body))!.group(1)!;
      expect(url, contains("/synthetic/"));
      final wrapper = await HttpClient().getUrl(Uri.parse(url));
      final body = await utf8.decodeStream(await wrapper.close());
      expect(body, contains("TYPE=SUBTITLES"));
      expect(body, contains('NAME="English"'));
      // Switching subtitles reloads the stream.
      await s.setSubtitle(null);
      expect(device.plainRequests.where((r) => r.path == "/play").length, 2);
      await s.setSubtitle(hls.subtitles.first);
      expect(device.plainRequests.where((r) => r.path == "/play").length, 3);
    });

    test("connect failure leaves the session disconnected", () async {
      final dead = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = dead.port;
      await dead.close();
      final s =
          session = AirPlaySession(
            CastDevice(
              id: "x",
              name: "Dead",
              protocol: CastProtocol.airplay,
              address: InternetAddress.loopbackIPv4,
              port: port,
            ),
          );
      await expectLater(s.connect(), throwsA(isA<SocketException>()));
      expect(s.state, SessionState.disconnected);
    });

    test(
      "a device answering neither probe still connects as AirPlay 1",
      () async {
        device.plain = (r) => PlainReply(404);
        final s = session = AirPlaySession(deviceFor(device, "0x1"));
        await s.connect();
        expect(s.state, SessionState.connected);
      },
    );
  });

  group("AirPlay 2", () {
    setUp(() {
      device.plain = v1Plain;
      device.encrypted = rtspOk();
    });

    test("transient pairing, encrypted play and controls", () async {
      final s = session = AirPlaySession(deviceFor(device, v2Features));
      await s.connect();
      expect(s.state, SessionState.connected);
      expect(device.switched, isTrue);
      expect(device.lastSecret, device.accessory.srpKey);
      await s.loadMedia(media);
      final targets =
          device.encryptedRequests
              .map((r) => "${r.method} ${r.target}")
              .toList();
      expect(targets.first, startsWith("SETUP "));
      expect(targets, contains("POST /play"));
      await Future<void>.delayed(const Duration(milliseconds: 1400));
      expect(s.position, const Duration(milliseconds: 7500));
      expect(s.state, SessionState.playing);
      await s.pause();
      await s.play();
      await s.seek(const Duration(seconds: 3));
      await s.stop();
      expect(device.encryptedRequests.last.target, "/stop");
      await s.disconnect();
    });

    test("stored credentials are verified with pair-verify", () async {
      final kp = await Ed25519Helper.pair();
      final creds = await device.accessory.credentialsFor(
        clientPrivate: kp.$1,
        clientPublic: kp.$2,
        id: "stored",
      );
      final s =
          session = AirPlaySession(
            deviceFor(device, v2NoPairing),
            credentials: creds,
          );
      await s.connect();
      expect(device.lastSecret, device.accessory.verifySecret);
      expect(device.plainRequests.map((r) => r.path), contains("/pair-verify"));
    });

    test("stale credentials ask the user to pair again", () async {
      final kp = await Ed25519Helper.pair();
      final other = await Ed25519Helper.pair();
      final creds = HapCredentials(
        clientPrivateKey: kp.$1,
        clientPublicKey: kp.$2,
        clientId: "stale",
        devicePublicKey: other.$2,
        deviceId: "x",
      );
      final s =
          session = AirPlaySession(
            deviceFor(device, v2NoPairing),
            credentials: creds,
          );
      await expectLater(s.connect(), throwsA(needsPairing));
      expect(s.state, SessionState.disconnected);
    });

    test("no credentials and no transient support need pairing", () async {
      final s = session = AirPlaySession(deviceFor(device, v2NoPairing));
      await expectLater(s.connect(), throwsA(needsPairing));
      expect(s.state, SessionState.disconnected);
    });

    test("a 403 on /info forces the encrypted path", () async {
      device.plain = (r) => r.path == "/info" ? PlainReply(403) : v1Plain(r);
      final s = session = AirPlaySession(deviceFor(device, "0x1"));
      await expectLater(s.connect(), throwsA(needsPairing));
    });

    test("pairSetup stores the credentials", () async {
      final s = session = AirPlaySession(deviceFor(device, v2NoPairing));
      final creds = await s.pairSetup("3939", clientId: "app-1");
      expect(creds.clientId, "app-1");
      expect(s.credentials, creds);
      expect(device.accessory.clientId, "app-1");
      final generated = await AirPlaySession(
        deviceFor(device, v2NoPairing),
      ).pairSetup("3939", triggerPinDisplay: false);
      expect(generated.clientId, matches(RegExp(r"^[0-9a-f-]{36}$")));
    });

    test(
      "a transient pairing failure is a network error, not pairing",
      () async {
        device.accessory.failAtStep = 1;
        final s = session = AirPlaySession(deviceFor(device, v2Features));
        await expectLater(s.connect(), throwsA(needsPairing));
      },
    );
  });

  test("dispose without connecting is safe", () {
    AirPlaySession(
      CastDevice(
        id: "d",
        name: "n",
        protocol: CastProtocol.airplay,
        address: InternetAddress.loopbackIPv4,
        port: 1,
      ),
    ).dispose();
  });
}

class Ed25519Helper {
  static Future<(Uint8List, Uint8List)> pair() async {
    final kp = await FakeAccessory.newEd25519();
    return kp;
  }
}
