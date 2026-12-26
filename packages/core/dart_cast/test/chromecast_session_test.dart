// ignore_for_file: avoid_dynamic_calls

import "dart:async";
import "dart:io";

import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/chromecast/proto/cast_channel.dart";
import "package:fake_async/fake_async.dart";
import "package:test/test.dart";

import "support/fake_cast_channel.dart";
import "support/http_fixture.dart";

class _Dyn {
  _Dyn(this.namespace, this.payload);
  final String? namespace;
  final Map<String, dynamic>? payload;
}

CastDevice _device() => CastDevice(
  id: "cc",
  name: "Living Room",
  protocol: CastProtocol.chromecast,
  address: InternetAddress("127.0.0.1"),
  port: 8009,
);

const _mp4 = CastMedia(
  url: "http://example.test/v.mp4",
  type: CastMediaType.mp4,
);

void main() {
  late FakeCastChannel ch;
  late ChromecastSession session;
  late MediaProxy proxy;

  Future<ChromecastSession> make({bool debug = false}) async {
    ch = FakeCastChannel();
    proxy = MediaProxy();
    session = ChromecastSession.withMocks(
      device: _device(),
      channel: ch,
      proxy: proxy,
      enableReceiverDebugNamespaces: debug,
    );
    return session;
  }

  tearDown(() async {
    session.dispose();
    await proxy.stop();
  });

  Future<void> connected({bool debug = false}) async {
    await make(debug: debug);
    await session.connect();
  }

  group("heartbeat", () {
    for (final answering in [false, true]) {
      test(
        answering
            ? "a device that answers stays connected"
            : "a device that stops answering is let go",
        () {
          fakeAsync((async) {
            make();
            session.connect();
            async.flushMicrotasks();
            expect(session.state, SessionState.connected);

            for (var i = 0; i < 6; i++) {
              async.elapse(const Duration(seconds: 5));
              if (answering) {
                ch.emit("urn:x-cast:com.google.cast.tp.heartbeat", {
                  "type": "PONG",
                });
              }
              async.flushMicrotasks();
            }

            expect(
              session.state,
              answering ? SessionState.connected : SessionState.disconnected,
            );
          });
        },
      );
    }
  });

  group("connect", () {
    test("handshakes with the receiver and the launched app", () async {
      await connected();
      expect(ch.host, "127.0.0.1");
      expect(ch.port, 8009);
      expect(session.state, SessionState.connected);
      expect(session.sessionId, "sess-1");
      expect(session.isHeartbeatActive, isTrue);
      final types = ch.sent.map((m) => "${m.destinationId}:${m.type}").toList();
      expect(types, [
        "receiver-0:CONNECT",
        "receiver-0:LAUNCH",
        "tp-1:CONNECT",
      ]);
      expect(ch.sent[1].json["appId"], "CC1AD845");
      expect(ch.sent.every((m) => m.sourceId == "sender-0"), isTrue);
    });

    test("reports the device volume from RECEIVER_STATUS", () async {
      await make();
      final volumes = <double>[];
      session.volumeStream.listen(volumes.add);
      await session.connect();
      await Future<void>.delayed(Duration.zero);
      expect(volumes, [0.5]);
    });

    test("a muted device is at no volume", () async {
      await connected();

      ch.emit(recvNs, {
        "type": "RECEIVER_STATUS",
        "status": {
          "applications": [
            {"transportId": "tp-1", "sessionId": "s", "appId": "x"},
          ],
          "volume": {"level": 0.7, "muted": true},
        },
      });
      await Future<void>.delayed(Duration.zero);

      expect(session.volume, 0);
    });

    test("optionally subscribes the debug namespaces", () async {
      await connected(debug: true);
      final namespaces = ch.sent.map((m) => m.namespace).toList();
      expect(namespaces, contains("urn:x-cast:com.google.cast.cac"));
      expect(namespaces, contains("urn:x-cast:com.google.cast.debugoverlay"));
    });

    test("a failing debug subscription never blocks connecting", () async {
      await make(debug: true);
      ch.throwForNamespaces = {"urn:x-cast:com.google.cast.cac"};
      await session.connect();
      expect(session.state, SessionState.connected);
    });

    test("heartbeat pings the receiver", () async {
      await connected();
      await Future<void>.delayed(const Duration(milliseconds: 5200));
      final pings = ch.sentOfType("PING", ns: hbNs);
      expect(pings, isNotEmpty);
      expect(pings.first.destinationId, "receiver-0");
    });

    test("ignores PONG, junk and payload-less messages", () async {
      await connected();
      ch.emit(hbNs, {"type": "PONG"});
      ch.controller.add({"namespace": recvNs});
      ch.controller.add(42);
      ch.controller.add(_Dyn(recvNs, {"type": "NOTHING"}));
      ch.controller.add(_Dyn(null, null));
      await Future<void>.delayed(Duration.zero);
      expect(session.state, SessionState.connected);
    });

    test("understands real protobuf messages", () async {
      await make();
      final connect = session.connect();
      await Future<void>.delayed(Duration.zero);
      // Replace the scripted answer with a real CastMessage.
      final msg =
          CastMessage()
            ..namespace_ = recvNs
            ..payloadUtf8 =
                '{"type":"RECEIVER_STATUS","status":{"applications":'
                '[{"transportId":"tp-2","sessionId":"s2","appId":"x"}]}}';
      ch.controller.add(msg);
      ch.controller.add(
        CastMessage()
          ..namespace_ = recvNs
          ..payloadUtf8 = "{bad",
      );
      await connect;
      expect(session.state, SessionState.connected);
      expect(ch.sent.last.destinationId, anyOf("tp-1", "tp-2"));
    });

    test(
      "a receiver status without apps does not complete the connect",
      () async {
        await make();
        ch.answerLaunch = false;
        final f = session.connect();
        var done = false;
        unawaited(f.then((_) => done = true, onError: (_) => done = true));
        ch.emit(recvNs, {"type": "RECEIVER_STATUS", "status": {}});
        ch.emit(recvNs, {
          "type": "RECEIVER_STATUS",
          "status": {"applications": []},
        });
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(done, isFalse);
        ch.emitReceiverStatus();
        await f;
        expect(session.state, SessionState.connected);
      },
    );
  });

  group("loading", () {
    test("refuses before connecting", () async {
      await make();
      expect(() => session.loadMedia(_mp4), throwsStateError);
    });

    test("sends a LOAD and settles into playing", () async {
      await connected();
      final positions = <Duration>[];
      session.positionStream.listen(positions.add);
      await session.loadMedia(
        const CastMedia(
          url: "http://example.test/v.mp4",
          type: CastMediaType.mp4,
          title: "Movie",
          imageUrl: "http://example.test/p.jpg",
          startPosition: Duration(seconds: 30),
        ),
      );
      final load = ch.sentOfType("LOAD").single;
      expect(load.destinationId, "tp-1");
      final media = load.json["media"] as Map<String, dynamic>;
      expect(media["contentType"], "video/mp4");
      expect(media["contentId"], startsWith(proxy.baseUrl!));
      expect(media["metadata"]["title"], "Movie");
      expect(media["metadata"]["images"], isNotEmpty);
      expect(load.json["currentTime"], 30);
      expect(session.state, SessionState.playing);
      expect(session.duration, const Duration(seconds: 120));
      expect(session.position, const Duration(milliseconds: 2500));
      await Future<void>.delayed(Duration.zero);
      expect(positions, isNotEmpty);
      expect(session.isPositionPollingActive, isTrue);
    });

    test("an explicit content type wins", () async {
      await connected();
      await session.loadMedia(
        const CastMedia(
          url: "http://example.test/a.flac",
          type: CastMediaType.mp4,
          contentType: "audio/flac",
        ),
      );
      final media = ch.sentOfType("LOAD").single.json["media"] as Map;
      expect(media["contentType"], "audio/flac");
    });

    test("registers subtitles and activates the default", () async {
      await connected();
      const en = CastSubtitle(
        url: "http://example.test/en.vtt",
        label: "English",
        language: "en",
        format: "vtt",
      );
      const nl = CastSubtitle(
        url: "http://example.test/nl.vtt",
        label: "Dutch",
        language: "nl",
        format: "vtt",
      );
      await session.loadMedia(
        const CastMedia(
          url: "http://example.test/v.mp4",
          type: CastMediaType.mp4,
          subtitles: [en, nl],
          defaultSubtitle: nl,
        ),
      );
      final load = ch.sentOfType("LOAD").single.json;
      final tracks = (load["media"] as Map)["tracks"] as List;
      expect(tracks.map((t) => (t as Map)["trackId"]), [1, 2]);
      expect(tracks[1]["language"], "nl");
      expect(load["activeTrackIds"], [2]);

      await session.setSubtitle(en);
      expect(ch.sentOfType("EDIT_TRACKS_INFO").last.json["activeTrackIds"], [
        1,
      ]);
      await session.setSubtitle(null);
      expect(ch.sentOfType("EDIT_TRACKS_INFO").last.json["activeTrackIds"], []);
      await session.setSubtitle(
        const CastSubtitle(
          url: "http://example.test/xx.vtt",
          label: "?",
          language: "xx",
          format: "vtt",
        ),
      );
      expect(ch.sentOfType("EDIT_TRACKS_INFO").last.json["activeTrackIds"], [
        1,
      ]);
    });

    test("a default subtitle outside the list starts with none", () async {
      await connected();
      const en = CastSubtitle(
        url: "http://example.test/en.vtt",
        label: "English",
        language: "en",
        format: "vtt",
      );
      await session.loadMedia(
        const CastMedia(
          url: "http://example.test/v.mp4",
          type: CastMediaType.mp4,
          subtitles: [en],
          defaultSubtitle: CastSubtitle(
            url: "http://example.test/other.vtt",
            label: "x",
            language: "x",
            format: "vtt",
          ),
        ),
      );
      expect(
        ch.sentOfType("LOAD").single.json.containsKey("activeTrackIds"),
        isFalse,
      );
    });

    test("a second load while one is running is ignored", () async {
      await connected();
      final a = session.loadMedia(_mp4);
      final b = session.loadMedia(_mp4);
      await Future.wait([a, b]);
      expect(ch.sentOfType("LOAD"), hasLength(1));
    });

    test("a rejected LOAD fails and returns to idle", () async {
      await connected();
      ch.onLoad =
          (id, sid) => [
            {"type": "LOAD_FAILED", "requestId": id, "detailedErrorCode": 905},
          ];
      await expectLater(
        session.loadMedia(_mp4),
        throwsA(
          isA<MediaLoadFailedException>().having(
            (e) => e.message,
            "message",
            contains("LOAD_FAILED [detailedErrorCode=905]"),
          ),
        ),
      );
    });

    test("an attributed IDLE/ERROR fails the load", () async {
      await connected();
      ch.onLoad =
          (id, sid) => [
            FakeCastChannel.mediaStatus(
              sid,
              "IDLE",
              requestId: id,
              idleReason: "ERROR",
            ),
          ];
      await expectLater(
        session.loadMedia(_mp4),
        throwsA(isA<MediaLoadFailedException>()),
      );
    });

    test("stale failures and empty statuses are ignored", () async {
      await connected();
      ch.onLoad =
          (id, sid) => [
            {"type": "LOAD_FAILED", "requestId": id + 50},
            {"type": "MEDIA_STATUS", "requestId": id, "status": []},
            {"type": "OTHER"},
            FakeCastChannel.mediaStatus(sid, "IDLE", requestId: id),
            FakeCastChannel.mediaStatus(
              sid + 77,
              "IDLE",
              requestId: 0,
              idleReason: "ERROR",
            ),
            FakeCastChannel.mediaStatus(sid, "BUFFERING", requestId: id),
          ];
      await session.loadMedia(_mp4);
      expect(session.state, SessionState.buffering);
    });

    test(
      "statuses from the previous media session do not end the wait",
      () async {
        await connected();
        await session.loadMedia(_mp4);
        const prior = 100;
        ch.onLoad =
            (id, sid) => [
              FakeCastChannel.mediaStatus(prior, "PLAYING", requestId: 0),
              FakeCastChannel.mediaStatus(sid, "PLAYING", requestId: id),
            ];
        await session.loadMedia(_mp4);
        expect(session.state, SessionState.playing);
      },
    );

    test("a transformer failure idles the session", () async {
      ch = FakeCastChannel();
      proxy = MediaProxy();
      session = ChromecastSession.withMocks(
        device: _device(),
        channel: ch,
        proxy: proxy,
        mediaTransformer: _ThrowingTransformer(),
      );
      await session.connect();
      await expectLater(session.loadMedia(_mp4), throwsStateError);
    });
  });

  group("remote HLS", () {
    late UpstreamServer up;
    setUp(() async => up = await UpstreamServer.start());
    tearDown(() => up.close());

    CastMedia hls(String path) =>
        CastMedia(url: "${up.base}$path", type: CastMediaType.hls);

    test("plays through the bare attempt first", () async {
      await connected();
      await session.loadMedia(hls("/m.m3u8"));
      final load = ch.sentOfType("LOAD").single.json["media"] as Map;
      expect(load["contentType"], "application/x-mpegURL");
      expect(load["contentId"], contains("/stream/"));
      expect(session.state, SessionState.playing);
    });

    test("falls back to the muxed attempt, plain source", () async {
      await connected();
      up.text("/m.m3u8", "#EXTM3U\n#EXTINF:4,\ns.ts\n#EXT-X-ENDLIST\n");
      var attempt = 0;
      ch.onLoad =
          (id, sid) =>
              attempt++ == 0
                  ? [
                    {"type": "LOAD_FAILED", "requestId": id},
                    // The dying session of the first attempt chatters afterwards.
                    FakeCastChannel.mediaStatus(
                      sid,
                      "IDLE",
                      requestId: 0,
                      idleReason: "ERROR",
                    ),
                  ]
                  : [FakeCastChannel.playing(id, sid)];
      await session.loadMedia(hls("/m.m3u8"));
      expect(ch.sentOfType("LOAD"), hasLength(2));
      expect(session.state, SessionState.playing);
      // A late broadcast from the deprecated first session is dropped.
      ch.emitMediaStatus(100, "IDLE", idleReason: "ERROR");
      await Future<void>.delayed(Duration.zero);
      expect(session.state, SessionState.playing);
    });

    test("falls back to the muxed attempt, alt-audio source", () async {
      await connected();
      up.text(
        "/master.m3u8",
        '#EXTM3U\n#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="a",NAME="En",DEFAULT=YES,URI="en.m3u8"\n'
            '#EXT-X-STREAM-INF:BANDWIDTH=1000000,AUDIO="a"\nvideo.m3u8\n',
      );
      up.text("/video.m3u8", "#EXTM3U\n#EXTINF:4,\nv0.ts\n#EXT-X-ENDLIST\n");
      up.text("/en.m3u8", "#EXTM3U\n#EXTINF:4,\na0.ts\n#EXT-X-ENDLIST\n");
      var attempt = 0;
      ch.onLoad =
          (id, sid) =>
              attempt++ == 0
                  ? [
                    {"type": "LOAD_CANCELLED", "requestId": id},
                  ]
                  : [FakeCastChannel.playing(id, sid)];
      await session.loadMedia(hls("/master.m3u8"));
      final second = ch.sentOfType("LOAD").last.json["media"] as Map;
      expect(second["contentId"], contains("/alt-audio/"));
    });

    test("fails when both attempts fail", () async {
      await connected();
      ch.onLoad =
          (id, sid) => [
            {"type": "ERROR", "requestId": id, "reason": "NOPE"},
          ];
      await expectLater(
        session.loadMedia(hls("/m.m3u8")),
        throwsA(isA<MediaLoadFailedException>()),
      );
      expect(ch.sentOfType("LOAD"), hasLength(2));
      expect(session.state, SessionState.idle);
    });
  });

  group("playback controls", () {
    test("need a media session", () async {
      await connected();
      expect(session.play(), throwsStateError);
      expect(session.pause(), throwsStateError);
      expect(session.stop(), throwsStateError);
      expect(session.seek(Duration.zero), throwsStateError);
      expect(session.setVolume(0.5), throwsStateError);
      expect(session.setSubtitle(null), throwsStateError);
    });

    test("send the matching media commands", () async {
      await connected();
      await session.loadMedia(_mp4);
      await session.play();
      await session.pause();
      await session.seek(const Duration(seconds: 90, milliseconds: 500));
      await session.setVolume(0.25);
      await session.stop();
      expect(ch.sentOfType("PLAY").single.json["mediaSessionId"], 100);
      expect(ch.sentOfType("PAUSE"), hasLength(1));
      expect(ch.sentOfType("SEEK").single.json["currentTime"], 90.5);
      final vol = ch.sentOfType("SET_VOLUME").single;
      expect(vol.namespace, recvNs);
      expect(vol.destinationId, "receiver-0");
      expect(vol.json["volume"]["level"], 0.25);
      // A level set here is meant to be heard.
      expect(vol.json["volume"]["muted"], isFalse);
      expect(ch.sentOfType("STOP", ns: mediaNs), hasLength(1));
      expect(session.isPositionPollingActive, isFalse);
    });

    test("status updates drive the state machine", () async {
      await connected();
      await session.loadMedia(_mp4);
      ch.emitMediaStatus(100, "PAUSED", currentTime: 5);
      await Future<void>.delayed(Duration.zero);
      expect(session.state, SessionState.paused);
      ch.emitMediaStatus(100, "PLAYING");
      ch.emitMediaStatus(100, "BUFFERING");
      await Future<void>.delayed(Duration.zero);
      expect(session.state, SessionState.buffering);
      ch.emitMediaStatus(100, "WHATEVER");
      ch.emit(mediaNs, {"type": "MEDIA_STATUS", "status": []});
      await Future<void>.delayed(Duration.zero);
      expect(session.state, SessionState.buffering);
      ch.emitMediaStatus(100, "PLAYING");
      ch.emitMediaStatus(100, "IDLE", idleReason: "FINISHED");
      await Future<void>.delayed(Duration.zero);
      expect(session.state, SessionState.idle);
      expect(session.isPositionPollingActive, isFalse);
    });

    test("resuming from pause re-asserts the active subtitle", () async {
      await connected();
      const en = CastSubtitle(
        url: "http://example.test/en.vtt",
        label: "English",
        language: "en",
        format: "vtt",
      );
      await session.loadMedia(
        const CastMedia(
          url: "http://example.test/v.mp4",
          type: CastMediaType.mp4,
          subtitles: [en],
          defaultSubtitle: en,
        ),
      );
      ch.emitMediaStatus(100, "PAUSED");
      await Future<void>.delayed(Duration.zero);
      ch.sent.clear();
      ch.emitMediaStatus(100, "PLAYING");
      await Future<void>.delayed(Duration.zero);
      final edits = ch.sentOfType("EDIT_TRACKS_INFO");
      expect(edits.map((e) => e.json["activeTrackIds"]), [
        [],
        [1],
      ]);
    });

    test("position polling asks for status", () async {
      await connected();
      await session.loadMedia(_mp4);
      ch.sent.clear();
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(ch.sentOfType("GET_STATUS", ns: mediaNs), isNotEmpty);
    });
  });

  group("teardown", () {
    test("disconnect closes both connections and the channel", () async {
      await connected();
      await session.loadMedia(_mp4);
      await session.disconnect();
      final closes = ch.sentOfType("CLOSE");
      expect(closes.map((c) => c.destinationId), ["tp-1", "receiver-0"]);
      expect(session.state, SessionState.disconnected);
      expect(session.sessionId, isNull);
      expect(ch.closed, isTrue);
      expect(session.isHeartbeatActive, isFalse);
    });

    test("disconnect survives send errors", () async {
      await connected();
      ch.throwOnSend = true;
      await session.disconnect();
      expect(session.state, SessionState.disconnected);
    });

    test("a closed stream means the socket was lost", () async {
      await connected();
      await session.loadMedia(_mp4);
      await ch.controller.close();
      await Future<void>.delayed(Duration.zero);
      expect(session.state, SessionState.disconnected);
      expect(session.isHeartbeatActive, isFalse);
      expect(session.isPositionPollingActive, isFalse);
    });

    test("a stream error means the socket was lost", () async {
      await connected();
      ch.controller.addError(const SocketException("reset"));
      await Future<void>.delayed(Duration.zero);
      expect(session.state, SessionState.disconnected);
      // A second loss report is a no-op.
      await ch.controller.close();
      await Future<void>.delayed(Duration.zero);
      expect(session.state, SessionState.disconnected);
    });
  });

  group("ChromecastSession.withMocks", () {
    test("builds its own proxy and transformer by default", () async {
      ch = FakeCastChannel();
      proxy = MediaProxy();
      session = ChromecastSession.withMocks(device: _device(), channel: ch);
      expect(session.state, SessionState.disconnected);
      expect(
        ChromecastSession(device: _device()).state,
        SessionState.disconnected,
      );
    });
  });
}

class _ThrowingTransformer implements MediaTransformer {
  @override
  Future<TransformedMedia> transform(CastMedia media, MediaProxy proxy) async =>
      throw StateError("no transform");
}
