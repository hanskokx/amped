import "package:amped/src/player/playback_clock.dart";
import "package:amped/src/player/playback_outputs.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:fake_async/fake_async.dart";
import "package:flutter_test/flutter_test.dart";

import "quiet_outputs.dart";

void main() {
  const Duration length = Duration(seconds: 100);

  late QuietAudio audio;
  late PlaybackOutputs outputs;
  late Playlist playlist;
  late PlaybackClock clock;
  late int notified;

  setUp(() async {
    audio = QuietAudio();
    outputs = PlaybackOutputs(audio: audio, video: null);
    playlist = Playlist();
    await playlist.add(["http://radio.test/song.mp3"]);
    playlist
      ..setCurrent(0)
      ..updateEntry(playlist.entryAt(0), duration: length);
    notified = 0;
    clock = PlaybackClock(playlist: playlist, outputs: outputs)
      ..addListener(() => notified++);
    addTearDown(playlist.dispose);
  });

  group("the ticker", () {
    test("ticks four times a second until it is stopped", () {
      fakeAsync((async) {
        int ticks = 0;
        clock.start(() => ticks++);
        async.elapse(const Duration(seconds: 1));
        expect(ticks, 4);
        clock.stop();
        async.elapse(const Duration(seconds: 1));
        expect(ticks, 4);
        expect(async.periodicTimerCount, 0);
      });
    });

    test("is one, however often it is started", () {
      fakeAsync((async) {
        int first = 0;
        int second = 0;
        clock
          ..start(() => first++)
          ..start(() => second++);
        async.elapse(const Duration(seconds: 1));
        expect((first, second), (0, 4));
        clock.stop();
        expect(async.periodicTimerCount, 0);
      });
    });

    test("ends with the clock", () {
      fakeAsync((async) {
        clock
          ..start(() {})
          ..dispose();
        expect(async.periodicTimerCount, 0);
      });
    });
  });

  group("what is shown", () {
    test("changes with the second or the step of the seek bar", () {
      expect(clock.show(const Duration(seconds: 50)), isTrue);
      expect((clock.position, clock.elapsedSec), (128, 50));
      // 100 seconds are 256 steps, so 200 ms is less than one.
      expect(clock.show(const Duration(milliseconds: 50200)), isFalse);
      expect(notified, 1);
      expect(clock.show(const Duration(milliseconds: 50400)), isTrue);
      expect((clock.position, clock.elapsedSec), (129, 50));
      expect(notified, 2);
    });

    test("has no place on the seek bar without a length", () {
      playlist.entryAt(0).duration = null;
      expect(clock.show(const Duration(seconds: 50)), isTrue);
      expect((clock.position, clock.elapsedSec), (0, 50));
    });

    test("does not pass the end of the seek bar", () {
      clock.show(const Duration(seconds: 101));
      expect((clock.position, clock.elapsedSec), (256, 101));
    });

    test("starts over, or where a track resumes, without notifying", () {
      clock.resumedAt(const Duration(seconds: 25), length);
      expect((clock.position, clock.elapsedSec), (64, 25));
      clock.reset();
      expect((clock.position, clock.elapsedSec), (0, 0));
      expect(notified, 0);
      expect(audio.calls, isEmpty);
    });
  });

  group("seeking", () {
    test("goes to a time, within the track", () {
      clock.seekTo(const Duration(seconds: 50));
      expect((clock.position, clock.elapsedSec), (128, 50));
      clock.seekTo(const Duration(seconds: -1));
      expect((clock.position, clock.elapsedSec), (0, 0));
      clock.seekTo(const Duration(seconds: 101));
      expect((clock.position, clock.elapsedSec), (256, 100));
      expect(audio.calls, ["seek 50", "seek 0", "seek 100"]);
      expect(notified, 3);
    });

    test("goes on from the elapsed time, within the track", () {
      clock
        ..seekTo(const Duration(seconds: 50))
        ..seekBy(const Duration(seconds: 5), isActive: true)
        ..seekBy(const Duration(seconds: -60), isActive: true)
        ..seekBy(const Duration(seconds: 500), isActive: true);
      expect(audio.calls, ["seek 50", "seek 55", "seek 0", "seek 100"]);
      expect(notified, 4);
    });

    test("by an amount does nothing while nothing plays", () {
      clock.seekBy(const Duration(seconds: 5), isActive: false);
      expect(audio.calls, isEmpty);
      expect(notified, 0);
    });

    test("does nothing without a length", () {
      playlist.entryAt(0).duration = null;
      clock
        ..seekTo(const Duration(seconds: 5))
        ..seekBy(const Duration(seconds: 5), isActive: true);
      playlist.clear();
      clock
        ..seekTo(const Duration(seconds: 5))
        ..seekBy(const Duration(seconds: 5), isActive: true);
      expect(audio.calls, isEmpty);
      expect(notified, 0);
    });

    test("goes to a step of the seek bar", () {
      clock.setSeek(64);
      expect((clock.position, clock.elapsedSec), (64, 25));
      clock.setSeek(300);
      expect((clock.position, clock.elapsedSec), (256, 100));
      expect(audio.calls, ["seek 25", "seek 100"]);
      expect(notified, 2);
    });

    test("to a step moves only the bar when there is no track", () {
      playlist.clear();
      clock.setSeek(64);
      expect((clock.position, clock.elapsedSec), (64, 0));
      expect(audio.calls, isEmpty);
      expect(notified, 1);
    });
  });

  group("the real count", () {
    test("matches the track's own seconds at normal speed", () {
      clock.show(const Duration(seconds: 50));
      expect(clock.realSec, 50);
    });

    test("counts half as fast at double speed", () {
      outputs.setSpeed(2);
      clock.show(const Duration(seconds: 10));
      expect(clock.realSec, 5);
      clock.show(const Duration(seconds: 30));
      expect(clock.realSec, 15);
      expect(clock.elapsedSec, 30);
    });

    test("counts twice as slow at half speed", () {
      outputs.setSpeed(0.5);
      clock.show(const Duration(seconds: 10));
      expect(clock.realSec, 20);
    });

    test("adds nothing while the position stands still", () {
      outputs.setSpeed(2);
      clock
        ..show(const Duration(seconds: 10))
        // A pause: the position does not move, so nothing is added.
        ..show(const Duration(seconds: 10));
      expect(clock.realSec, 5);
      clock.show(const Duration(seconds: 30));
      expect(clock.realSec, 15);
    });

    test("re-anchors on a backward jump without a seek", () {
      outputs.setSpeed(2);
      clock
        ..show(const Duration(seconds: 30))
        // No seek moved the track back: the count only re-anchors.
        ..show(const Duration(seconds: 10));
      expect(clock.realSec, 15);
      clock.show(const Duration(seconds: 30));
      expect(clock.realSec, 25);
    });

    test("moves by the jump on a seek, both ways", () {
      outputs.setSpeed(2);
      clock.show(const Duration(seconds: 30));
      clock.seekTo(const Duration(seconds: 10));
      expect(clock.realSec, 5);
      clock.seekTo(const Duration(seconds: 50));
      expect(clock.realSec, 25);
    });

    test("moves by the jump when the elapsed seconds are set", () {
      outputs.setSpeed(2);
      clock.show(const Duration(seconds: 30));
      clock.elapsedSec = 10;
      expect(clock.realSec, 5);
    });

    test("starts over with the track", () {
      outputs.setSpeed(2);
      clock.show(const Duration(seconds: 30));
      clock.reset();
      expect(clock.realSec, 0);
    });

    test("starts a resumed track at the real time it stands for", () {
      outputs.setSpeed(2);
      clock.resumedAt(const Duration(seconds: 25), length);
      expect(clock.realSec, 12.5);
      clock.show(const Duration(seconds: 45));
      expect(clock.realSec, 22.5);
    });

    test("follows the speed from the moment it changes", () {
      clock.show(const Duration(seconds: 10));
      outputs.setSpeed(2);
      clock.show(const Duration(seconds: 30));
      expect(clock.realSec, 20);
    });
  });

  test("a track has overrun half a second past its length", () {
    const Duration end = Duration(milliseconds: 100500);
    expect(PlaybackClock.hasOverrun(end, length), isTrue);
    expect(
      PlaybackClock.hasOverrun(end - const Duration(milliseconds: 1), length),
      isFalse,
    );
    expect(PlaybackClock.hasOverrun(end, Duration.zero), isFalse);
  });
}
