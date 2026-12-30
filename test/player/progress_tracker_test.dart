import "package:amped/src/player/play_requests.dart";
import "package:amped/src/player/playback_outputs.dart";
import "package:amped/src/player/progress_tracker.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter_test/flutter_test.dart";

import "quiet_outputs.dart";

void main() {
  const Duration length = Duration(seconds: 100);
  const Duration at = Duration(seconds: 42);
  const String song = "http://radio.test/song.mp3";
  const String book = "http://radio.test/book.mp3";
  final String episode = SourceLocation.build("server", "episode.mp3");

  late QuietAudio audio;
  late PlaybackOutputs outputs;
  late PlayRequests requests;
  late Playlist playlist;
  late ProgressTracker progress;
  late List<(String, Duration, bool)> reported;
  late List<String> counted;

  setUp(() async {
    audio = QuietAudio()..position = at;
    outputs = PlaybackOutputs(audio: audio, video: null);
    requests = PlayRequests();
    playlist = Playlist();
    addTearDown(playlist.dispose);
    reported = [];
    counted = [];
    progress =
        ProgressTracker(
            playlist: playlist,
            outputs: outputs,
            requests: requests,
          )
          ..keepsPlace = ((location) => location == book)
          ..playCounter = ((entry) => counted.add(entry.location))
          ..progressReporter = (entry, position, total, {required finished}) {
            expect(total, length);
            reported.add((entry.location, position, finished));
          };
    await playlist.add([episode, book, song]);
  });

  /// Has entry [index] start, [total] long.
  void start(int index, {Duration total = length}) {
    final int request = requests.begin();
    playlist
      ..setCurrent(index)
      ..updateEntry(playlist.entryAt(index), duration: total);
    requests.loaded(request);
    progress.trackStarted(playlist.entryAt(index));
  }

  group("a place", () {
    test("is told of a source's track and one that keeps its place", () {
      for (int i = 0; i < 3; i++) {
        start(i);
        progress.report();
      }
      expect(reported, [(episode, at, false), (book, at, false)]);
      expect(
        [for (final entry in playlist.entries) progress.keeps(entry)],
        [true, true, false],
      );
    });

    test("is the one given, or the end of a finished track", () {
      start(0);
      progress
        ..report(at: const Duration(seconds: 7))
        ..report(finished: true);
      expect(reported, [
        (episode, const Duration(seconds: 7), false),
        (episode, length, true),
      ]);
    });

    test("is the device's while casting", () {
      start(0);
      outputs.cast = QuietDevice()..position = const Duration(seconds: 60);
      progress.report();
      expect(reported, [(episode, const Duration(seconds: 60), false)]);
    });

    test("is not told until the track that loads has started", () {
      start(0);
      final int request = requests.begin();
      progress.report();
      expect(reported, isEmpty);
      requests.loaded(request);
      progress.report();
      expect(reported, isEmpty);
      progress
        ..trackStarted(playlist.entryAt(0))
        ..report();
      expect(reported, hasLength(1));
    });

    test("is not told of a track made current without playing it", () {
      start(0);
      playlist
        ..setCurrent(1)
        ..updateEntry(playlist.entryAt(1), duration: length);
      progress.report();
      expect(reported, isEmpty);
    });

    test("is not told after the track finished, until one starts", () {
      start(0);
      progress
        ..report(finished: true)
        ..report();
      expect(reported, hasLength(1));
      start(0);
      progress.report();
      expect(reported, hasLength(2));
    });

    test("is not told of a stream, or with nobody to tell", () {
      start(0, total: Duration.zero);
      progress.report();
      start(0);
      progress
        ..progressReporter = null
        ..report();
      expect(reported, isEmpty);
    });
  });

  group("telling it again is due", () {
    test("15 seconds on, and after a jump back", () {
      start(0);
      expect(progress.due(const Duration(milliseconds: 14999)), isFalse);
      expect(progress.due(const Duration(seconds: 15)), isTrue);
      progress.report();
      expect(progress.due(const Duration(seconds: 50)), isFalse);
      expect(progress.due(const Duration(seconds: 57)), isTrue);
      expect(progress.due(const Duration(seconds: 28)), isFalse);
      expect(progress.due(const Duration(seconds: 27)), isTrue);
    });

    test("counted from where the track was resumed", () {
      start(0);
      progress.resumedAt(const Duration(seconds: 60));
      expect(progress.due(const Duration(seconds: 70)), isFalse);
      expect(progress.due(const Duration(seconds: 75)), isTrue);
    });
  });

  group("a play counts", () {
    test("once for each start", () {
      start(2);
      progress
        ..countPlay()
        ..countPlay();
      expect(counted, [song]);
      start(2);
      progress.countPlay();
      expect(counted, [song, song]);
    });

    test("never for a stream", () {
      start(2, total: Duration.zero);
      progress.countPlay();
      expect(counted, isEmpty);
    });

    test("never with no track", () {
      playlist.clear();
      progress.countPlay();
      expect(counted, isEmpty);
    });
  });
}
