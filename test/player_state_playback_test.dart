import "dart:io";

import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

/// "Plays" every track with a fixed length, and records the volume and the
/// seeks it is given.
class _Engine extends AudioEngine {
  final List<double> volumes = [];
  final List<Duration> seeks = [];
  int stops = 0;
  Duration at = Duration.zero;

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async => const Duration(seconds: 100);

  @override
  void setVolume(double volume) => volumes.add(volume);

  @override
  void seek(Duration position) => seeks.add(position);

  @override
  Duration get position => at;

  @override
  Future<void> stop() async => stops++;
}

void main() {
  late Directory dir;
  late _Engine engine;
  late PlayerState player;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync("player_playback_test");
    engine = _Engine();
    player = PlayerState(store: MemoryKeyValueStore(), engine: engine);
    await player.playlist.add([
      for (final name in ["a", "b"])
        (File("${dir.path}/$name.mp3")..createSync()).path,
    ]);
  });

  tearDown(() async {
    // Not disposed (but in the test of it): the playlist reads tags in the
    // background, and notifies when done.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    dir.deleteSync(recursive: true);
  });

  test("fading out with nothing playing just stops", () async {
    await player.fadeOutAndStop();
    expect(player.playing, isFalse);
    expect(engine.volumes, isEmpty);
  });

  test(
    "a fade lowers the volume step by step, then stops and restores it",
    () async {
      await player.playIndex(0);
      expect(player.playing, isTrue);
      await player.fadeOutAndStop();
      expect(player.playing, isFalse);
      // Down to nothing, then back to where it was.
      expect(engine.volumes.first, greaterThan(engine.volumes[5]));
      expect(engine.volumes[engine.volumes.length - 2], 0);
      expect(engine.volumes.last, greaterThan(0));
    },
  );

  test("another track starting ends the fade without stopping it", () async {
    await player.playIndex(0);
    final fade = player.fadeOutAndStop();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await player.playIndex(1);
    await fade;
    expect(player.playing, isTrue);
  });

  test("seeking by an amount is kept to the track", () async {
    await player.playIndex(0);
    player.playlist.currentEntry!;
    player.seekBy(const Duration(seconds: 30));
    player.seekBy(const Duration(seconds: -500));
    player.seekBy(const Duration(seconds: 500));
    expect(engine.seeks, isNotEmpty);
    // The seek bar has 256 steps.
    expect(engine.seeks.first.inMilliseconds, closeTo(30000, 400));
    expect(engine.seeks[1], Duration.zero);
    expect(engine.seeks.last.inMilliseconds, greaterThan(99000));
  });

  test("seeking with nothing playing does nothing", () {
    player.seekBy(const Duration(seconds: 30));
    expect(engine.seeks, isEmpty);
  });

  test("the position follows the engine while it plays", () async {
    await player.playIndex(0);
    engine.at = const Duration(seconds: 42);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(player.elapsedSec, 42);
  });

  test("disposing a player that plays stops its engine", () async {
    await player.playIndex(0);
    final before = engine.stops;
    // The tags are read by now.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    player.dispose();
    expect(engine.stops, greaterThan(before));
  });

  group("a stream that fails", () {
    test("falls back to the downloaded copy", () async {
      final failing = _FailingEngine(1);
      final state = PlayerState(store: MemoryKeyValueStore(), engine: failing);
      await state.playlist.add([
        (File("${dir.path}/a.mp3")..createSync()).path,
        (File("${dir.path}/b.mp3")..createSync()).path,
      ]);
      state.downloads = _FakeDownloads(
        state.playlist.entryAt(0).location,
        "${dir.path}/copy.mp3",
      );
      await state.playIndex(0);
      // The retry runs in the background.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final location = state.playlist.entryAt(0).location;
      // The same track was asked for twice: the stream, then its copy.
      expect(failing.locations, [location, location]);
      expect(state.playing, isTrue);
    });

    test(
      "a copy that will not play either does not try a third time",
      () async {
        final failing = _FailingEngine(99);
        final state = PlayerState(
          store: MemoryKeyValueStore(),
          engine: failing,
        );
        await state.playlist.add([
          (File("${dir.path}/a.mp3")..createSync()).path,
          (File("${dir.path}/b.mp3")..createSync()).path,
        ]);
        state.downloads = _FakeDownloads(
          state.playlist.entryAt(0).location,
          "${dir.path}/copy.mp3",
        );
        await state.playIndex(0);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        // The stream and its copy were tried, then playback moved on to
        // the next track, which fails too and has no copy.
        expect(failing.locations, [
          state.playlist.entryAt(0).location,
          state.playlist.entryAt(0).location,
          state.playlist.entryAt(1).location,
        ]);
        expect(state.playing, isFalse);
      },
    );

    test("is moved on from when there is no download", () async {
      final failing = _FailingEngine(1);
      final state = PlayerState(store: MemoryKeyValueStore(), engine: failing);
      await state.playlist.add([
        (File("${dir.path}/a.mp3")..createSync()).path,
        (File("${dir.path}/b.mp3")..createSync()).path,
      ]);
      await state.playIndex(0);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      // No copy to fall back to: the next track plays.
      expect(failing.locations, [
        state.playlist.entryAt(0).location,
        state.playlist.entryAt(1).location,
      ]);
      expect(state.playing, isTrue);
    });
  });
}

/// "Plays" tracks that fail the first [failures] times, recording the
/// locations it was asked for.
class _FailingEngine extends AudioEngine {
  _FailingEngine(this.failures);

  int failures;
  final List<String> locations = [];

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async {
    locations.add(location);
    if (failures-- > 0) return null;
    return const Duration(seconds: 100);
  }

  @override
  Future<void> stop() async {}
}

/// Has a finished copy of [location] at [path], and of nothing else.
class _FakeDownloads extends ChangeNotifier implements DownloadService {
  _FakeDownloads(this.location, this.path);

  final String location;
  final String path;

  @override
  String? localPathOf(String asked) => asked == location ? path : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
