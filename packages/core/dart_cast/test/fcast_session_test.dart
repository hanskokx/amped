import "dart:async";
import "dart:io";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/protocols/fcast/fcast_codec.dart";
import "package:dart_cast/src/protocols/fcast/fcast_framing.dart";
import "package:dart_cast/src/protocols/fcast/fcast_schema.dart";
import "package:flat_buffers/flat_buffers.dart" as fb;
import "package:test/test.dart";

import "support/fake_fcast_transport.dart";

CastDevice fcastDevice() => CastDevice(
  id: "fcast-test-1",
  name: "Test Receiver",
  protocol: CastProtocol.fcast,
  address: InternetAddress.loopbackIPv4,
  port: 46899,
  metadata: const {
    "fp": "bIUK4WTTunmM6Zo0fampYrMDKnnWYzH1DOZlCoJL+nw=",
    "v": "4",
  },
);

CastMedia movie({List<CastSubtitle> subtitles = const []}) => CastMedia(
  url: "http://example.com/movie.mp4",
  type: CastMediaType.mp4,
  title: "Movie",
  subtitles: subtitles,
);

CastSubtitle subtitle(String label, String url) => CastSubtitle(
  url: url,
  label: label,
  language: "en",
  format: "vtt",
);

/// Connects a session against a fresh fake transport and registers tear-down.
Future<(FcastSession, FakeFcastTransport)> connectedSession() async {
  final transport = FakeFcastTransport();
  final session = FcastSession.withMocks(
    device: fcastDevice(),
    transport: transport,
  );
  addTearDown(session.dispose);
  await session.connect();
  return (session, transport);
}

void main() {
  group("construction", () {
    test("the default constructor wires the real transport", () {
      // The app-facing constructor; tests use withMocks, so this is the
      // only path that proves the default transport is created and the
      // session disposes cleanly without ever connecting.
      final session = FcastSession(device: fcastDevice());
      expect(session.state, SessionState.disconnected);
      session.dispose();
    });
  });

  group("connect", () {
    test("sends the introductions in order and reaches connected", () async {
      final (session, transport) = await connectedSession();
      expect(transport.connectCalls, 1);
      expect(transport.connectedDevice?.id, "fcast-test-1");
      expect(session.state, SessionState.connected);

      final sent = transport.sentMessages;
      expect(sent, hasLength(2));
      expect(
        sent[0],
        isA<FcastSenderIntroductionMessage>()
            .having(
              (m) => m.deviceInfo.displayName,
              "displayName",
              "Amped",
            )
            .having((m) => m.deviceInfo.appName, "appName", "Amped"),
      );
      expect(sent[1], isA<FcastCompanionHelloRequestMessage>());
    });

    test("a failed connect closes the transport and disconnects", () async {
      final transport =
          FakeFcastTransport()
            ..throwOnConnect = true
            ..connectError = const SocketException("no route");
      final session = FcastSession.withMocks(
        device: fcastDevice(),
        transport: transport,
      );
      addTearDown(session.dispose);
      await expectLater(
        session.connect(),
        throwsA(isA<SocketException>()),
      );
      expect(session.state, SessionState.disconnected);
      expect(transport.closeCalls, 1);
    });

    test("ignores a CompanionHelloResponse from the receiver", () async {
      final (session, transport) = await connectedSession();
      transport.emitMessage(
        const FcastCompanionHelloResponseMessage(providerId: 1),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(session.state, SessionState.connected);
    });

    test("a packet stream error drops the session", () async {
      final (session, transport) = await connectedSession();
      // A socket that broke mid-read errors the stream instead of
      // closing it cleanly; the session treats both as a lost connection.
      transport.emitStreamError(const SocketException("reset by peer"));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(session.state, SessionState.disconnected);
    });
  });

  group("loadMedia", () {
    test("sends Load, the progress interval and mapped fields", () async {
      final (session, transport) = await connectedSession();
      transport.sent.clear(); // drop the handshake messages
      await session.loadMedia(movie());

      expect(session.state, SessionState.playing);
      final load =
          transport.sentMessagesOfType(FcastMessageType.load).single
              as FcastLoadMessage;
      final item = load.mediaItem;
      expect(item.container, "video/mp4");
      expect(item.title, "Movie");
      // The receiver fetches from the local proxy, not example.com.
      expect(item.sourceUrl, startsWith("http://"));
      expect(item.sourceUrl, isNot(contains("example.com")));
      expect(item.startTime, isNull);

      // The progress-push request queues right behind the Load, as the
      // reference sender does.
      final flatbufs =
          transport.sent.where((p) => p.opcode == FcastOpcode.flatbuf).toList();
      expect(flatbufs, hasLength(2));
      expect(
        unpackFcastMessage(flatbufs[0].body!),
        isA<FcastLoadMessage>(),
      );
      final interval =
          unpackFcastMessage(flatbufs[1].body!)
              as FcastSetProgressUpdateIntervalMessage;
      expect(interval.interval, const Duration(milliseconds: 500));
    });

    test("waits for the receiver's first playable state", () async {
      final (session, transport) = await connectedSession();
      transport.onLoad =
          (_) => [
            fcastFlatbuf(
              const FcastPlaybackStateChangedMessage(
                FcastPlaybackState.buffering,
              ),
            ),
          ];
      await session.loadMedia(movie());
      // BUFFERING is playable, so the load completes there.
      expect(session.state, SessionState.buffering);
    });

    test("an Error packet fails the load and returns to idle", () async {
      final (session, transport) = await connectedSession();
      transport.onLoad = (_) => null; // receiver stays silent
      final future = session.loadMedia(movie());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      transport.emitError(FcastErrorKind.unsupportedFormat, packetNum: 3);
      await expectLater(future, throwsA(isA<MediaLoadFailedException>()));
      expect(session.state, SessionState.idle);
    });

    test("a lost connection fails the load with ConnectionLost", () async {
      final (session, transport) = await connectedSession();
      transport.onLoad = (_) => null;
      final future = session.loadMedia(movie());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      transport.loseConnection();
      await expectLater(future, throwsA(isA<ConnectionLostException>()));
      expect(session.state, SessionState.disconnected);
    });

    test("a second loadMedia while loading is ignored", () async {
      final (session, transport) = await connectedSession();
      transport.onLoad = (_) => null;
      final first = session.loadMedia(movie());
      await session.loadMedia(movie()); // ignored
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(
        transport.sentMessagesOfType(FcastMessageType.load),
        hasLength(1),
      );
      transport.loseConnection();
      await expectLater(first, throwsA(isA<ConnectionLostException>()));
    });

    test("loadMedia before connect throws", () async {
      final session = FcastSession.withMocks(
        device: fcastDevice(),
        transport: FakeFcastTransport(),
      );
      addTearDown(session.dispose);
      await expectLater(
        session.loadMedia(movie()),
        throwsA(isA<StateError>()),
      );
    });

    test("registers subtitles with the default one selected", () async {
      final (session, transport) = await connectedSession();
      final en = subtitle("English", "http://example.com/en.vtt");
      final fr = subtitle("French", "http://example.com/fr.vtt");
      await session.loadMedia(
        CastMedia(
          url: "http://example.com/movie.mp4",
          type: CastMediaType.mp4,
          subtitles: [en, fr],
          defaultSubtitle: fr,
        ),
      );

      final subs =
          transport
              .sentMessagesOfType(FcastMessageType.addSubtitleSource)
              .cast<FcastAddSubtitleSourceMessage>()
              .toList();
      expect(subs, hasLength(2));
      // Upstream URLs go through the proxy; labels travel verbatim.
      expect(subs[0].name, "English");
      expect(subs[0].select, isFalse);
      expect(subs[0].url, isNot(contains("example.com")));
      expect(subs[1].name, "French");
      expect(subs[1].select, isTrue);
    });

    test("a local file loads through the proxy's file route", () async {
      final (session, transport) = await connectedSession();
      await session.loadMedia(
        const CastMedia.file(
          filePath: "/movies/movie.mkv",
          type: CastMediaType.mkv,
          title: "Movie",
        ),
      );

      final load =
          transport.sentMessagesOfType(FcastMessageType.load).single
              as FcastLoadMessage;
      final item = load.mediaItem;
      // The file route carries the extension so the receiver sniffs the
      // container; an FCast receiver plays Matroska as it is.
      expect(item.sourceUrl, contains("/file/"));
      expect(item.sourceUrl, endsWith(".mkv"));
      expect(item.container, "video/x-matroska");
    });

    test(
      "a supplied source loads with its extension and mapped type",
      () async {
        final (session, transport) = await connectedSession();
        await session.loadMedia(
          CastMedia.source(
            MediaSource.bytes(const [1, 2, 3]),
            type: CastMediaType.mpegTs,
            fileExtension: "ts",
            title: "Stream",
          ),
        );

        final load =
            transport.sentMessagesOfType(FcastMessageType.load).single
                as FcastLoadMessage;
        final item = load.mediaItem;
        expect(item.sourceUrl, endsWith(".ts"));
        expect(item.container, "video/mp2t");
      },
    );

    test("a paused first state completes the load", () async {
      final (session, transport) = await connectedSession();
      // A receiver with autoplay off answers Load with PAUSED; the load
      // still completes — paused is a playable state.
      transport.onLoad =
          (_) => [
            fcastFlatbuf(
              const FcastPlaybackStateChangedMessage(
                FcastPlaybackState.paused,
              ),
            ),
          ];
      await session.loadMedia(movie());
      expect(session.state, SessionState.paused);
    });

    test("a silent receiver times out the load", () async {
      final (session, transport) = await connectedSession();
      transport.onLoad = (_) => null; // the receiver never acknowledges
      // The receiver still answers keep-alive pings, so only the load
      // timeout ends this test — not the keep-alive drop.
      transport.autoPong = true;
      await expectLater(
        session.loadMedia(movie()),
        throwsA(isA<MediaLoadFailedException>()),
      );
      // The timeout returns the session to idle, ready for the next load.
      expect(session.state, SessionState.idle);
    }, timeout: const Timeout(Duration(seconds: 25)));
  });

  group("receiver pushes", () {
    test("progress, duration and volume reach the streams", () async {
      final (session, transport) = await connectedSession();
      final positions = <Duration>[];
      final durations = <Duration>[];
      final volumes = <double>[];
      session.positionStream.listen(positions.add);
      session.durationStream.listen(durations.add);
      session.volumeStream.listen(volumes.add);

      await session.loadMedia(movie());
      transport.emitProgress(
        position: const Duration(seconds: 12),
        duration: const Duration(minutes: 3),
      );
      transport.emitVolume(0.4);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(session.position, const Duration(seconds: 12));
      expect(session.duration, const Duration(minutes: 3));
      expect(positions, [const Duration(seconds: 12)]);
      expect(durations, [const Duration(minutes: 3)]);
      // The wire format is float32, so 0.4 arrives rounded.
      expect(volumes, [closeTo(0.4, 1e-6)]);
    });

    test("a state push from connected is dropped as invalid", () async {
      final (session, transport) = await connectedSession();
      transport.emitPlaybackState(FcastPlaybackState.playing);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      // connected -> playing is not a valid transition; the push is dropped.
      expect(session.state, SessionState.connected);
    });

    test("paused, playing and ended pushes drive the session", () async {
      final (session, transport) = await connectedSession();
      await session.loadMedia(movie());
      expect(session.state, SessionState.playing);

      transport.emitPlaybackState(FcastPlaybackState.paused);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(session.state, SessionState.paused);

      transport.emitPlaybackState(FcastPlaybackState.playing);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(session.state, SessionState.playing);

      // Ended maps to idle — SessionState has no ended.
      transport.emitPlaybackState(FcastPlaybackState.ended);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(session.state, SessionState.idle);
    });

    test("the receiver introduction is logged without state change", () async {
      final (session, transport) = await connectedSession();
      transport.emitReceiverIntroduction();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(session.state, SessionState.connected);
    });

    test("a packet with no message payload is ignored", () async {
      final (session, transport) = await connectedSession();
      // A Packet table with a type field but no payload: the codec decodes
      // it to an unknown message, and the session leaves it alone.
      final b = fb.Builder();
      b.startTable(1);
      b.addUint8(0, FcastMessageType.playbackStateChanged.value);
      b.finish(b.endTable());
      transport.emit(FcastPacket(FcastOpcode.flatbuf, b.buffer));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(session.state, SessionState.connected);
    });

    test("an undecodable body is ignored", () async {
      final (session, transport) = await connectedSession();
      // An empty body throws inside the codec; the session catches it and
      // keeps running rather than dropping the connection.
      transport.emit(FcastPacket(FcastOpcode.flatbuf, Uint8List(0)));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(session.state, SessionState.connected);
    });
  });

  group("playback controls", () {
    test("commands before a load throw StateError", () async {
      final (session, _) = await connectedSession();
      Future<void> expectThrows(Future<void> Function() command) =>
          expectLater(command(), throwsA(isA<StateError>()));
      await expectThrows(session.play);
      await expectThrows(session.pause);
      await expectThrows(session.stop);
      await expectThrows(() => session.seek(Duration.zero));
      await expectThrows(() => session.setVolume(0.5));
      await expectThrows(() => session.setSubtitle(null));
    });

    test("play, pause, seek and volume map to v4 commands", () async {
      final (session, transport) = await connectedSession();
      await session.loadMedia(movie());
      transport.sent.clear();

      await session.play();
      await session.pause();
      await session.seek(const Duration(seconds: 42));
      await session.setVolume(0.25);

      final playback =
          transport
              .sentMessagesOfType(FcastMessageType.playbackStateChanged)
              .cast<FcastPlaybackStateChangedMessage>()
              .toList();
      expect(playback.map((m) => m.state), [
        FcastPlaybackState.playing,
        FcastPlaybackState.paused,
      ]);
      final seek =
          transport.sentMessagesOfType(FcastMessageType.progressChanged).single
              as FcastProgressChangedMessage;
      expect(seek.position, const Duration(seconds: 42));
      expect(seek.duration, isNull);
      final volume =
          transport.sentMessagesOfType(FcastMessageType.volumeChanged).single
              as FcastVolumeChangedMessage;
      expect(volume.volume, closeTo(0.25, 1e-6));
    });

    test("stop sends StopPlayback and blocks further commands", () async {
      final (session, transport) = await connectedSession();
      await session.loadMedia(movie());
      transport.sent.clear();

      await session.stop();
      expect(
        transport.sentMessagesOfType(FcastMessageType.stopPlayback),
        hasLength(1),
      );
      // The receiver broadcasts Idle back; the session waits for it.
      await expectLater(
        session.play(),
        throwsA(isA<StateError>()),
      );
    });
  });

  group("subtitle track mapping", () {
    test("TracksAvailable titles map track ids back to URLs", () async {
      final (session, transport) = await connectedSession();
      final en = subtitle("English", "http://example.com/en.vtt");
      await session.loadMedia(
        CastMedia(
          url: "http://example.com/movie.mp4",
          type: CastMediaType.mp4,
          subtitles: [en],
        ),
      );
      transport.sent.clear();

      // The receiver republishes the exact name we sent as the title.
      transport.emitTracks(const [
        FcastMediaTrack(id: 5, iso639: "eng", title: "English"),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await session.setSubtitle(en);
      final change =
          transport.sentMessagesOfType(FcastMessageType.changeTrack).single
              as FcastChangeTrackMessage;
      expect(change.trackId, 5);
      expect(change.trackType, FcastTrackType.subtitle);
    });

    test("setSubtitle(null) disables without an id", () async {
      final (session, transport) = await connectedSession();
      await session.loadMedia(movie());
      transport.sent.clear();

      await session.setSubtitle(null);
      final change =
          transport.sentMessagesOfType(FcastMessageType.changeTrack).single
              as FcastChangeTrackMessage;
      expect(change.trackId, isNull);
      expect(change.trackType, FcastTrackType.subtitle);
    });

    test(
      "an unknown subtitle registers, then learns its id from a push",
      () async {
        final (session, transport) = await connectedSession();
        await session.loadMedia(movie()); // no subtitles at load time
        transport.sent.clear();

        final de = subtitle("German", "http://example.com/de.vtt");
        // Unknown URL: register through the proxy and select immediately.
        await session.setSubtitle(de);
        final add =
            transport
                    .sentMessagesOfType(FcastMessageType.addSubtitleSource)
                    .single
                as FcastAddSubtitleSourceMessage;
        expect(add.name, "German");
        expect(add.select, isTrue);
        expect(add.url, isNot(contains("example.com")));

        // The receiver's push teaches the session the track id …
        transport.emitTracks(const [
          FcastMediaTrack(id: 9, iso639: "ger", title: "German"),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        // … so the next select addresses the track directly.
        transport.sent.clear();
        await session.setSubtitle(de);
        final change =
            transport.sentMessagesOfType(FcastMessageType.changeTrack).single
                as FcastChangeTrackMessage;
        expect(change.trackId, 9);
      },
    );
  });

  group("keep-alive", () {
    test("answers a receiver ping with a pong", () async {
      final (session, transport) = await connectedSession();
      transport.emitPing();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        transport.sent.where((p) => p.opcode == FcastOpcode.pong),
        hasLength(1),
      );
    });

    test("pings after three idle ticks and resets on the pong", () async {
      final (session, transport) = await connectedSession();
      // Three seconds of silence -> one ping, mirroring the reference
      // session's TICKS_BEFORE_PING. Real-time waits, like the Chromecast
      // heartbeat tests.
      await Future<void>.delayed(const Duration(milliseconds: 3300));
      expect(
        transport.sent.where((p) => p.opcode == FcastOpcode.ping),
        hasLength(1),
      );

      // ANY inbound packet clears the pong wait and the idle counter, so
      // the next ping is another three seconds out — not within this test.
      transport.emit(const FcastPacket(FcastOpcode.pong));
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(
        transport.sent.where((p) => p.opcode == FcastOpcode.ping),
        hasLength(1),
      );
    });

    test("drops the session after six idle ticks without a pong", () async {
      final (session, transport) = await connectedSession();
      // Tick 3 pings; ticks 4-6 stay silent, and at tick 6 the session
      // drops — twice TICKS_BEFORE_PING with the ping unanswered, as the
      // reference session does. Real-time waits, like the Chromecast
      // heartbeat tests.
      await Future<void>.delayed(const Duration(milliseconds: 6700));
      // No second ping: once the pong wait is on, ticks only count down
      // to the drop, they never re-ping.
      expect(
        transport.sent.where((p) => p.opcode == FcastOpcode.ping),
        hasLength(1),
      );
      expect(session.state, SessionState.disconnected);
    });
  });

  group("disconnect", () {
    test("closes the transport and clears the loaded state", () async {
      final (session, transport) = await connectedSession();
      await session.loadMedia(movie());

      await session.disconnect();
      expect(session.state, SessionState.disconnected);
      expect(transport.closeCalls, 1);
      // Closing the socket IS the disconnect — no goodbye packet.
      expect(
        transport.sent.where((p) => p.opcode != FcastOpcode.flatbuf),
        isEmpty,
      );
      // The loaded flag is gone, so commands are refused again.
      await expectLater(session.play(), throwsA(isA<StateError>()));
    });

    test("a transport that fails to close still disconnects", () async {
      final (session, transport) = await connectedSession();
      transport.throwOnClose = true;
      // A socket stuck in a bad state makes close() throw; the session
      // logs the cleanup failure and completes the disconnect anyway.
      await session.disconnect();
      expect(session.state, SessionState.disconnected);
      expect(transport.closeCalls, 1);
    });

    test("a disconnect during load fails it with ConnectionLost", () async {
      final (session, transport) = await connectedSession();
      transport.onLoad = (_) => null;
      final future = session.loadMedia(movie());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      // Attach the expectation before disconnecting: the load future
      // completes with an error inside disconnect(), and an error with no
      // listener yet would surface as an unhandled async error.
      final expectation = expectLater(
        future,
        throwsA(isA<ConnectionLostException>()),
      );
      await session.disconnect();
      await expectation;
    });
  });
}
