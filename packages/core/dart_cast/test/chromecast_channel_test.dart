// ignore_for_file: avoid_dynamic_calls

import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/chromecast/cast_media_channel.dart";
import "package:dart_cast/src/protocols/chromecast/cast_receiver_channel.dart";
import "package:dart_cast/src/protocols/chromecast/castv2_channel.dart";
import "package:dart_cast/src/protocols/chromecast/proto/cast_channel.dart";
import "package:test/test.dart";

Map<String, dynamic> _j(String s) => jsonDecode(s) as Map<String, dynamic>;

CastMessage _msg(String ns, String payload) =>
    CastMessage()
      ..protocolVersion = CastMessage_ProtocolVersion.CASTV2_1_0
      ..sourceId = "a"
      ..destinationId = "b"
      ..namespace_ = ns
      ..payloadType = CastMessage_PayloadType.STRING
      ..payloadUtf8 = payload;

void main() {
  group("CastMessage protobuf", () {
    test("round-trips every field", () {
      final m = _msg("urn:x", "{}")..payloadBinary = [1, 2, 3];
      final back = CastMessage.fromBuffer(m.writeToBuffer());
      expect(back.protocolVersion, CastMessage_ProtocolVersion.CASTV2_1_0);
      expect(back.sourceId, "a");
      expect(back.destinationId, "b");
      expect(back.namespace_, "urn:x");
      expect(back.payloadType, CastMessage_PayloadType.STRING);
      expect(back.payloadUtf8, "{}");
      expect(back.payloadBinary, [1, 2, 3]);
      expect(back.hasProtocolVersion(), isTrue);
      expect(back.hasSourceId(), isTrue);
      expect(back.hasDestinationId(), isTrue);
      expect(back.hasNamespace_(), isTrue);
      expect(back.hasPayloadType(), isTrue);
      expect(back.hasPayloadUtf8(), isTrue);
      expect(back.hasPayloadBinary(), isTrue);
    });

    test("encodes golden bytes", () {
      final bytes =
          (CastMessage()
                ..protocolVersion = CastMessage_ProtocolVersion.CASTV2_1_0
                ..sourceId = "s"
                ..destinationId = "d"
                ..namespace_ = "n"
                ..payloadType = CastMessage_PayloadType.BINARY
                ..payloadBinary = [9])
              .writeToBuffer();
      expect(bytes, [
        0x08, 0x00, // protocol version
        0x12, 0x01, 0x73, // source
        0x1a, 0x01, 0x64, // destination
        0x22, 0x01, 0x6e, // namespace
        0x28, 0x01, // payload type BINARY
        0x3a, 0x01, 0x09, // binary payload
      ]);
    });

    test("clone and empty instances are independent", () {
      final m = _msg("n", "p");
      final c = m.clone();
      c.payloadUtf8 = "q";
      expect(m.payloadUtf8, "p");
      expect(m.createEmptyInstance().hasPayloadUtf8(), isFalse);
      expect(
        CastMessage_PayloadType.valueOf(1),
        CastMessage_PayloadType.BINARY,
      );
      expect(CastMessage_PayloadType.valueOf(7), isNull);
      expect(
        CastMessage_ProtocolVersion.valueOf(0),
        CastMessage_ProtocolVersion.CASTV2_1_0,
      );
      expect(CastMessage_ProtocolVersion.valueOf(9), isNull);
    });
  });

  group("CastV2Channel framing", () {
    test("length prefix is big endian", () {
      expect(CastV2Channel.writeLength(0x01020304), [1, 2, 3, 4]);
      expect(
        CastV2Channel.readLength(Uint8List.fromList([0, 0, 1, 0])),
        256,
      );
    });

    test("frameMessage prefixes the encoded message", () {
      final m = _msg("n", "p");
      final f = CastV2Channel.frameMessage(m);
      final body = m.writeToBuffer();
      expect(f.sublist(0, 4), CastV2Channel.writeLength(body.length));
      expect(f.sublist(4), body);
    });

    test("parseMessages reassembles split and coalesced frames", () async {
      final a = CastV2Channel.frameMessage(_msg("n1", "one"));
      final b = CastV2Channel.frameMessage(_msg("n2", "two"));
      final all = [...a, ...b];
      final chunks = <List<int>>[
        all.sublist(0, 2), // partial header
        all.sublist(2, 9), // header done, body partial
        all.sublist(9, a.length + 3), // rest of a, start of b
        all.sublist(a.length + 3),
      ];
      final out =
          await CastV2Channel.parseMessages(
            Stream.fromIterable(chunks),
          ).toList();
      expect(out.map((m) => m.payloadUtf8), ["one", "two"]);
      final both =
          await CastV2Channel.parseMessages(
            Stream.value(all),
          ).toList();
      expect(both, hasLength(2));
    });

    test("not-connected errors", () {
      final c = CastV2Channel();
      expect(() => c.messageStream, throwsStateError);
      expect(
        () => c.sendMessage(
          namespace: "n",
          sourceId: "s",
          destinationId: "d",
          payload: "{}",
        ),
        throwsStateError,
      );
    });
  });

  group("namespace channels", () {
    test("receiver builders", () {
      expect(_j(CastReceiverChannel.buildConnect())["type"], "CONNECT");
      expect(_j(CastReceiverChannel.buildClose())["type"], "CLOSE");
      expect(_j(CastReceiverChannel.buildPing())["type"], "PING");
      expect(_j(CastReceiverChannel.buildLaunch())["appId"], "CC1AD845");
      expect(_j(CastReceiverChannel.buildLaunch("X"))["appId"], "X");
      expect(_j(CastReceiverChannel.buildGetStatus())["type"], "GET_STATUS");
      expect(_j(CastReceiverChannel.buildStop("s"))["sessionId"], "s");
      final v = _j(CastReceiverChannel.buildSetVolume(level: 0.3, muted: true));
      expect(v["volume"], {"level": 0.3, "muted": true});
      expect(_j(CastReceiverChannel.buildSetVolume())["volume"], isEmpty);
      final a = _j(CastReceiverChannel.buildGetStatus())["requestId"] as int;
      final b = _j(CastReceiverChannel.buildGetStatus())["requestId"] as int;
      expect(b, a + 1);
    });

    test("receiver instance builders count requests", () {
      final c = CastReceiverChannel();
      expect(_j(c.buildLaunchWithId())["requestId"], 1);
      expect(_j(c.buildLaunchWithId("Y"))["appId"], "Y");
      expect(_j(c.buildGetStatusWithId())["requestId"], 3);
      expect(_j(c.buildStopWithId("s"))["sessionId"], "s");
      final v = _j(c.buildSetVolumeWithId(level: 1, muted: false));
      expect(v["volume"], {"level": 1, "muted": false});
      expect(_j(c.buildSetVolumeWithId())["requestId"], 6);
    });

    test("receiver status parsing", () {
      const app = '{"transportId":"t","sessionId":"s","appId":"a"}';
      final info = CastReceiverChannel.parseReceiverStatus(
        _j(
          '{"status":{"applications":[$app],'
          '"volume":{"level":0.4,"muted":true}}}',
        ),
      );
      expect(info!.transportId, "t");
      expect(info.sessionId, "s");
      expect(info.appId, "a");
      expect(info.volumeLevel, 0.4);
      expect(info.isMuted, isTrue);
      final noVolume = CastReceiverChannel.parseReceiverStatus(
        _j('{"status":{"applications":[$app]}}'),
      );
      expect(noVolume!.volumeLevel, isNull);
      expect(noVolume.isMuted, isFalse);
      expect(CastReceiverChannel.parseReceiverStatus({}), isNull);
      expect(
        CastReceiverChannel.parseReceiverStatus(
          _j('{"status":{"applications":[]}}'),
        ),
        isNull,
      );
      expect(
        CastReceiverChannel.parseReceiverStatus(_j('{"status":{}}')),
        isNull,
      );
      expect(CastReceiverChannel.isPong({"type": "PONG"}), isTrue);
      expect(CastReceiverChannel.isPong({"type": "PING"}), isFalse);
    });

    test("media builders", () {
      final c = CastMediaChannel();
      final load = _j(
        c.buildLoad(
          contentId: "u",
          contentType: "video/mp4",
          title: "T",
          imageUrl: "i",
          startPosition: 12.5,
          subtitles: [
            const CastMediaTrack(
              trackId: 1,
              url: "s.vtt",
              name: "En",
              language: "en",
            ),
          ],
          activeTrackIds: [1],
          streamType: "LIVE",
        ),
      );
      expect(load["requestId"], 1);
      expect(load["currentTime"], 12.5);
      expect(load["activeTrackIds"], [1]);
      final media = load["media"] as Map;
      expect(media["streamType"], "LIVE");
      expect(media["metadata"]["title"], "T");
      expect(media["metadata"]["images"], [
        {"url": "i"},
      ]);
      expect(media["tracks"][0], {
        "trackId": 1,
        "type": "TEXT",
        "subtype": "SUBTITLES",
        "trackContentId": "s.vtt",
        "trackContentType": "text/vtt",
        "name": "En",
        "language": "en",
      });
      final bare = _j(c.buildLoad(contentId: "u", contentType: "t"));
      expect(bare["currentTime"], 0);
      expect(bare.containsKey("activeTrackIds"), isFalse);
      expect((bare["media"] as Map).containsKey("tracks"), isFalse);
      expect(_j(c.buildPlay(5))["type"], "PLAY");
      expect(_j(c.buildPause(5))["mediaSessionId"], 5);
      expect(_j(c.buildStop(5))["type"], "STOP");
      expect(_j(c.buildSeek(5, 3.5))["currentTime"], 3.5);
      expect(
        _j(c.buildSetVolume(5, level: 0.1, muted: false))["volume"],
        {"level": 0.1, "muted": false},
      );
      expect(_j(c.buildSetVolume(5))["volume"], isEmpty);
      expect(_j(c.buildGetStatus())["type"], "GET_STATUS");
      expect(_j(c.buildEditTracksInfo(5, [2]))["activeTrackIds"], [2]);
    });

    test("media status parsing", () {
      final s = CastMediaChannel.parseMediaStatus(
        _j(
          '{"status":[{"mediaSessionId":7,"playerState":"IDLE",'
          '"currentTime":4,"idleReason":"ERROR","media":{"duration":90},'
          '"volume":{"level":0.2,"muted":true}}]}',
        ),
      );
      expect(s!.mediaSessionId, 7);
      expect(s.playerState, "IDLE");
      expect(s.currentTime, 4.0);
      expect(s.duration, 90.0);
      expect(s.volumeLevel, 0.2);
      expect(s.isMuted, isTrue);
      expect(s.idleReason, "ERROR");
      final minimal = CastMediaChannel.parseMediaStatus(
        _j('{"status":[{"mediaSessionId":1,"playerState":"PLAYING"}]}'),
      );
      expect(minimal!.currentTime, 0.0);
      expect(minimal.duration, isNull);
      expect(minimal.volumeLevel, 1.0);
      expect(CastMediaChannel.parseMediaStatus({}), isNull);
      expect(CastMediaChannel.parseMediaStatus(_j('{"status":[]}')), isNull);
    });
  });

  group("over TLS", () {
    late Directory dir;
    late SecureServerSocket server;
    late SecurityContext ctx;
    final received = <CastMessage>[];
    final connections = <Socket>[];

    setUpAll(() async {
      dir = await Directory.systemTemp.createTemp("cast_tls");
      final key = "${dir.path}/k.pem";
      final cert = "${dir.path}/c.pem";
      final r = await Process.run("openssl", [
        "req", "-x509", "-newkey", "rsa:2048", "-nodes", //
        "-keyout", key, "-out", cert, "-days", "2", "-subj", "/CN=localhost",
      ]);
      expect(r.exitCode, 0, reason: "${r.stderr}");
      ctx =
          SecurityContext()
            ..useCertificateChain(cert)
            ..usePrivateKey(key);
    });

    tearDownAll(() async => dir.delete(recursive: true));

    setUp(() async {
      received.clear();
      server = await SecureServerSocket.bind(
        InternetAddress.loopbackIPv4,
        0,
        ctx,
      );
      server.listen((s) {
        connections.add(s);
        CastV2Channel.parseMessages(s).listen((m) {
          received.add(m);
          _respond(s, m);
        }, onError: (_) {});
      });
    });

    tearDown(() async {
      for (final c in connections) {
        c.destroy();
      }
      connections.clear();
      await server.close();
    });

    test("the channel sends and receives framed messages", () async {
      final ch = CastV2Channel();
      await ch.connect("127.0.0.1", port: server.port);
      final first = ch.messageStream.first;
      ch.sendMessage(
        namespace: "urn:x",
        sourceId: "s",
        destinationId: "d",
        payload: '{"type":"PING"}',
      );
      final echo = await first.timeout(const Duration(seconds: 5));
      expect(echo.namespace_, "urn:x");
      expect(echo.payloadUtf8, '{"type":"PONG"}');
      expect(received.single.sourceId, "s");
      expect(received.single.payloadType, CastMessage_PayloadType.STRING);
      await ch.close();
    });

    test("a full session runs over the real transport", () async {
      final device = CastDevice(
        id: "cc",
        name: "TLS",
        protocol: CastProtocol.chromecast,
        address: InternetAddress.loopbackIPv4,
        port: server.port,
      );
      final s = ChromecastSession(device: device);
      await s.connect();
      expect(s.state, SessionState.connected);
      expect(s.sessionId, "sess-tls");
      await s.loadMedia(
        const CastMedia(
          url: "http://example.test/v.mp4",
          type: CastMediaType.mp4,
        ),
      );
      expect(s.state, SessionState.playing);
      await s.pause();
      await s.disconnect();
      final types =
          received
              .map((m) => (jsonDecode(m.payloadUtf8) as Map)["type"])
              .toList();
      expect(
        types,
        containsAll(["CONNECT", "LAUNCH", "LOAD", "PAUSE", "CLOSE"]),
      );
      s.dispose();
    });
  });
}

/// A minimal receiver: acknowledges the handshake and any LOAD.
void _respond(Socket s, CastMessage m) {
  final payload = jsonDecode(m.payloadUtf8) as Map<String, dynamic>;
  void reply(String ns, Map<String, dynamic> body) {
    s.add(
      CastV2Channel.frameMessage(
        CastMessage()
          ..protocolVersion = CastMessage_ProtocolVersion.CASTV2_1_0
          ..sourceId = m.destinationId
          ..destinationId = m.sourceId
          ..namespace_ = ns
          ..payloadType = CastMessage_PayloadType.STRING
          ..payloadUtf8 = jsonEncode(body),
      ),
    );
  }

  switch (payload["type"]) {
    case "PING":
      reply(m.namespace_, {"type": "PONG"});
    case "LAUNCH":
      reply("urn:x-cast:com.google.cast.receiver", {
        "type": "RECEIVER_STATUS",
        "status": {
          "applications": [
            {"transportId": "tp", "sessionId": "sess-tls", "appId": "CC1AD845"},
          ],
          "volume": {"level": 1.0, "muted": false},
        },
      });
    case "LOAD":
      reply("urn:x-cast:com.google.cast.media", {
        "type": "MEDIA_STATUS",
        "requestId": payload["requestId"],
        "status": [
          {"mediaSessionId": 1, "playerState": "PLAYING", "currentTime": 0},
        ],
      });
  }
}
