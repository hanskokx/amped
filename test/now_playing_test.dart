import "dart:io";

import "package:amped/src/app/media_session.dart";
import "package:amped/src/app/now_playing.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

class _Engine extends AudioEngine {
  final List<Duration> seeks = [];

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async => const Duration(minutes: 4);

  @override
  void setPaused(bool paused) {}
  @override
  void setVolume(double volume) {}
  @override
  void seek(Duration position) => seeks.add(position);
  @override
  Future<void> stop() async {}
}

class _Session implements MediaSession {
  final List<Map<String, Object?>> infos = [];
  final List<Uint8List?> artwork = [];
  bool disposed = false;

  @override
  Future<void> setNowPlaying(Map<String, Object?> info) async =>
      infos.add(info);
  @override
  Future<void> setArtwork(Uint8List? bytes) async => artwork.add(bytes);
  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late _Engine engine;
  late PlayerState player;
  late _Session session;
  late NowPlaying nowPlaying;
  late List<String> covers;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync("now_playing");
    engine = _Engine();
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: engine,
    );
    session = _Session();
    covers = [];
    nowPlaying = NowPlaying(
      player,
      const MethodChannel("test/now_playing"),
      session: session,
      readCover: (path) async {
        covers.add(path);
        return Uint8List.fromList([1, 2, 3]);
      },
    );
    await player.playlist.add([
      (File("${dir.path}/a.mp3")..createSync()).path,
      (File("${dir.path}/b.mp3")..createSync()).path,
    ]);
  });

  tearDown(() {
    nowPlaying.dispose();
    dir.deleteSync(recursive: true);
  });

  test("publishes the track that starts, and its cover", () async {
    await player.playIndex(0);
    await pumpEventQueue();
    final info = session.infos.last;
    expect(info["state"], "playing");
    expect(info["duration"], 240);
    expect(info["elapsed"], 0);
    expect(covers, [player.playlist.currentEntry!.location]);
    expect(session.artwork.last, [1, 2, 3]);
  });

  group("with a fallback picture", () {
    final fallback = Uint8List.fromList([9, 9, 9]);
    Uint8List? cover;

    setUp(() {
      cover = null;
      nowPlaying.dispose();
      nowPlaying = NowPlaying(
        player,
        const MethodChannel("test/now_playing"),
        session: session,
        readCover: (_) async => cover,
        readFallback: () async => fallback,
      );
    });

    test("a track with no cover is shown with it", () async {
      await player.playIndex(0);
      await pumpEventQueue();

      expect(session.artwork.last, fallback);
    });

    test("a track with a cover keeps its own", () async {
      cover = Uint8List.fromList([1]);
      await player.playIndex(0);
      await pumpEventQueue();

      expect(session.artwork.last, [1]);
    });

    test("a station is shown with it", () async {
      await player.playlist.add(["https://example.com/radio"]);
      await player.playIndex(2);
      await pumpEventQueue();

      expect(session.artwork.last, fallback);
    });
  });

  test("pausing and stopping are published once each", () async {
    await player.playIndex(0);
    await pumpEventQueue();
    final before = session.infos.length;
    player.pause();
    await pumpEventQueue();
    expect(session.infos.last["state"], "paused");
    expect(session.infos.length, before + 1);
    // A change that is not one the OS needs says nothing.
    player.notifyListeners();
    await pumpEventQueue();
    expect(session.infos.length, before + 1);
    player.stop();
    await pumpEventQueue();
    expect(session.infos.last["state"], "stopped");
  });

  test("a seek is published, a small drift is not", () async {
    await player.playIndex(0);
    await pumpEventQueue();
    final before = session.infos.length;
    player.elapsedSec = 1;
    player.notifyListeners();
    await pumpEventQueue();
    expect(session.infos.length, before);
    player.elapsedSec = 90;
    player.notifyListeners();
    await pumpEventQueue();
    expect(session.infos.last["elapsed"], 90);
  });

  test("a stream has no cover to read", () async {
    player.playlist.clear();
    await pumpEventQueue();
    covers.clear();
    await player.playlist.add(["http://radio.example/stream"]);
    await player.playIndex(0);
    await pumpEventQueue();
    expect(covers, isEmpty);
    expect(session.artwork.last, isNull);
  });

  group("commands from the system", () {
    test("play, pause and toggle", () async {
      nowPlaying.handleCommand("play");
      await pumpEventQueue();
      expect(player.playing, isTrue);
      nowPlaying.handleCommand("play");
      expect(player.playing, isTrue);
      nowPlaying.handleCommand("pause");
      expect(player.paused, isTrue);
      nowPlaying.handleCommand("pause");
      nowPlaying.handleCommand("togglePlayPause");
      await pumpEventQueue();
      expect(player.playing, isTrue);
      nowPlaying.handleCommand("togglePlayPause");
      expect(player.paused, isTrue);
    });

    test("stop, next and previous", () async {
      await player.playIndex(0);
      nowPlaying.handleCommand("next");
      await pumpEventQueue();
      expect(player.playlist.current, 1);
      nowPlaying.handleCommand("previous");
      await pumpEventQueue();
      expect(player.playlist.current, 0);
      nowPlaying.handleCommand("stop");
      expect(player.playing, isFalse);
      nowPlaying.handleCommand("unknown");
    });

    test("seek moves to the position in seconds", () async {
      await player.playIndex(0);
      await pumpEventQueue();
      nowPlaying.handleCommand("seek", position: 60);
      expect(engine.seeks.last.inSeconds, closeTo(60, 1));
      engine.seeks.clear();
      nowPlaying.handleCommand("seek");
      expect(engine.seeks, isEmpty);
    });
  });

  test("dispose lets the session go", () async {
    nowPlaying.dispose();
    await pumpEventQueue();
    expect(session.disposed, isTrue);
  });

  group("the runner's session", () {
    const channel = MethodChannel("test/session");
    final calls = <MethodCall>[];
    Object? Function() reply = () => null;

    setUp(() {
      calls.clear();
      reply = () => null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return reply();
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test("sends the track and the cover over the channel", () async {
      final channelSession = ChannelMediaSession(channel);
      await channelSession.setNowPlaying({"title": "x"});
      await channelSession.setArtwork(Uint8List.fromList([9]));
      await channelSession.dispose();
      expect(calls.map((c) => c.method), [
        "setNowPlaying",
        "setNowPlayingArtwork",
      ]);
    });

    test(
      "a platform without a session, or a failing one, is no error",
      () async {
        final channelSession = ChannelMediaSession(channel);
        reply = () => throw MissingPluginException();
        await channelSession.setNowPlaying({});
        reply = () => throw PlatformException(code: "x");
        await channelSession.setNowPlaying({});
      },
    );
  });
}
