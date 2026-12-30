import "package:amped/src/player/equalizer.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";

import "player_bench.dart";

/// What a listener sees with nothing playing.
const Seen _stopped = (
  playing: false,
  paused: false,
  playIcon: 2,
  position: 0,
  elapsedSec: 0,
);

/// What a listener sees while a track plays, [elapsedSec] into it.
Seen _playing([int elapsedSec = 0]) => (
  playing: true,
  paused: false,
  playIcon: 0,
  position: elapsedSec * 256 ~/ 100,
  elapsedSec: elapsedSec,
);

/// What a listener sees while a track is paused, [elapsedSec] into it.
Seen _paused([int elapsedSec = 0]) => (
  playing: false,
  paused: true,
  playIcon: 1,
  position: elapsedSec * 256 ~/ 100,
  elapsedSec: elapsedSec,
);

/// A way in which the start of a track can be held up.
typedef _Hold = ({
  String name,
  String location,
  Wait wait,

  /// How many times the player passes the wait before the one that is held.
  int after,

  /// What the wait fails with, or null when it does not.
  Object? error,

  /// Whether the track can't be played once the wait is over.
  bool unplayable,
});

_Hold _hold(
  String name,
  String location,
  Wait wait, {
  int after = 0,
  Object? error,
  bool unplayable = false,
}) => (
  name: name,
  location: location,
  wait: wait,
  after: after,
  error: error,
  unplayable: unplayable,
);

void main() {
  const a = "http://radio.test/a.mp3";
  const b = "http://radio.test/b.mp3";
  const c = "http://radio.test/c.mp3";
  const clip = "http://radio.test/clip.mp4";

  late PlayerBench bench;
  late PlayerState player;

  setUp(() {
    bench = PlayerBench();
    player = bench.player;
  });

  tearDown(() {
    player.stop();
    PlayerBench.clearSources();
  });

  Future<void> add(List<String> locations) async {
    await bench.playlist.add(locations);
    bench.seen.clear();
  }

  /// Plays the track at [index], and goes [seconds] into it.
  Future<void> playInto(int index, int seconds) async {
    await player.playIndex(index);
    player.seekTo(Duration(seconds: seconds));
    bench.audio.at = Duration(seconds: seconds);
    bench.seen.clear();
  }

  group("the listeners are told", () {
    test("of a track that starts, once its length is known and once it "
        "plays", () async {
      await add([a, b]);
      await player.playIndex(0);
      expect(bench.seen, [_stopped, _playing()]);
    });

    test("of another track made current first, while nothing plays", () async {
      await add([a, b]);
      await player.playIndex(1);
      expect(bench.seen, [_stopped, _stopped, _playing()]);
    });

    test("of the next track while the one before still shows", () async {
      await add([a, b]);
      await playInto(0, 50);
      await player.playIndex(1);
      expect(bench.seen, [_playing(50), _playing(50), _playing()]);
    });

    test("of a track that resumes, at its start and then at its "
        "place", () async {
      await add([a]);
      player.startNextAt(a, const Duration(seconds: 25));
      await player.playIndex(0);
      expect(bench.seen, [_stopped, _playing(), _playing(25)]);
    });

    test("once of a pause, and once of its end", () async {
      await add([a]);
      await playInto(0, 50);
      player.pause();
      expect(bench.seen, [_paused(50)]);
      player.pause();
      expect(bench.seen, [_paused(50), _playing(50)]);
    });

    test("once when Play ends a pause", () async {
      await add([a]);
      await playInto(0, 50);
      player.pause();
      bench.seen.clear();
      player.togglePlay();
      expect(bench.seen, [_playing(50)]);
    });

    test("nothing of a pause with nothing playing", () async {
      await add([a]);
      player.pause();
      expect(bench.seen, isEmpty);
    });

    test("once of a stop, also with nothing playing", () async {
      await add([a]);
      await playInto(0, 50);
      player.stop();
      expect(bench.seen, [_stopped]);
      player.stop();
      expect(bench.seen, [_stopped, _stopped]);
    });

    test("of the Video window before the stop of its video", () async {
      await add([clip]);
      await player.playIndex(0);
      // The length, the window that opens, and the video that plays.
      expect(bench.seen, [_stopped, _stopped, _playing()]);
      bench.seen.clear();
      player.stop();
      expect(bench.seen, [_playing(), _stopped]);
    });

    test("of the track after one that ends", () async {
      await add([a, b]);
      await playInto(0, 50);
      bench.audio.finish();
      await pumpEventQueue();
      expect(player.playlist.current, 1);
      expect(bench.seen, [_playing(50), _playing(50), _playing()]);
    });

    test("once when the last track ends", () async {
      await add([a]);
      await playInto(0, 50);
      bench.audio.finish();
      await pumpEventQueue();
      expect(bench.seen, [_stopped]);
    });

    test(
      "of a stop between a track that can't be played and the next",
      () async {
        bench.unplayable.add(b);
        await add([a, b, c]);
        await playInto(0, 50);
        await player.playIndex(1);
        await pumpEventQueue();
        expect(bench.audio.played, [a, b, c]);
        expect(bench.seen, [
          // b is current, and can't be played.
          _playing(50),
          _stopped,
          // c is current, has a length, and plays.
          _stopped,
          _stopped,
          _playing(),
        ]);
      },
    );

    test("once of a last track that can't be played", () async {
      bench.unplayable.add(a);
      await add([a]);
      await player.playIndex(0);
      await pumpEventQueue();
      expect(bench.seen, [_stopped]);
      expect(player.stopRequests.value, 1);
    });

    test("nothing of an index outside the playlist", () async {
      await add([a]);
      await player.playIndex(-1);
      await player.playIndex(1);
      expect(bench.seen, isEmpty);
      expect(bench.audio.played, isEmpty);
    });

    test("once of a seek", () async {
      await add([a]);
      await playInto(0, 50);
      player.seekBy(const Duration(seconds: -25));
      expect(bench.seen, [_playing(25)]);
    });

    test("nothing by the ticker while nothing moves", () async {
      await add([a]);
      await playInto(0, 50);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(bench.seen, isEmpty);
      bench.audio.at = const Duration(seconds: 75);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(bench.seen, [_playing(75)]);
    });
  });

  group("a track held at", () {
    final share = SourceLocation.build("nas", "a.mp3");
    final shareClip = SourceLocation.build("nas", "clip.mkv");
    final shareSpx = SourceLocation.build("nas", "a.spx");
    final server = SourceLocation.build("plex", "a.m4a");
    const gone = RemoteFileException("gone");

    late List<String> reported;
    late List<String> unreadable;

    /// The tracks whose place was asked for, and whose login was.
    late List<String> offered;
    late List<String> signIns;

    setUp(() {
      bench
        ..useSources()
        ..remote.beside = ["clip.srt"];
      reported = [];
      unreadable = [];
      offered = [];
      signIns = [];
      SourceLocation.shareSignIn =
          (location, error, {required isWanted, required onChecking}) async {
            signIns.add(location);
            return ShareSignIn.unavailable;
          };
      player
        ..resumeOffer = (entry) async {
          offered.add(entry.location);
          return const Duration(seconds: 30);
        }
        ..progressReporter = (entry, at, length, {required finished}) {
          reported.add(entry.location);
        }
        ..onUnreadable = (entry, index) async {
          unreadable.add(entry.location);
          return true;
        };
    });

    final holds = <_Hold>[
      _hold("its tags", share, Wait.tags),
      _hold("the genre of its preset", share, Wait.tags, after: 1),
      _hold("the share's address", share, Wait.shareResolver),
      _hold(
        "a share's address that fails",
        share,
        Wait.shareResolver,
        error: gone,
      ),
      _hold("the copy of its file", share, Wait.fetch),
      _hold("a copy that fails", share, Wait.fetch, error: gone),
      _hold("the stream of a video", shareClip, Wait.stream),
      _hold("a stream that fails", shareClip, Wait.stream, error: gone),
      _hold("a media server's address", server, Wait.resolver),
      _hold(
        "a media server's address that fails",
        server,
        Wait.resolver,
        error: gone,
      ),
      _hold("the audio engine's stop", shareClip, Wait.audioStop),
      _hold("the start of a video", shareClip, Wait.videoPlay),
      _hold(
        "the start of a video that can't be played",
        shareClip,
        Wait.videoPlay,
        unplayable: true,
      ),
      _hold("its decoder", shareSpx, Wait.extract),
      _hold(
        "a decoder that fails",
        shareSpx,
        Wait.extract,
        unplayable: true,
      ),
      _hold("the audio engine", a, Wait.audioPlay),
      _hold(
        "an audio engine that fails",
        a,
        Wait.audioPlay,
        unplayable: true,
      ),
    ];

    for (final hold in holds) {
      late Future<void> first;

      /// Plays the held track, as far as its wait.
      Future<void> start() async {
        // AUTO is on from the start, with a genre that has a preset.
        player.setEqAuto(true);
        await add([b, hold.location, c]);
        player.playlist.entryAt(1).genres = const ["Rock"];
        bench.hold(hold.wait, after: hold.after);
        first = player.playIndex(1);
        await pumpEventQueue();
        expect(bench.reached, isTrue);
        // Only what comes after the wait is of interest. A preset that was
        // applied before it stays.
        bench.seen.clear();
      }

      Future<void> letGo() async {
        if (hold.unplayable) {
          bench.unplayable.addAll([
            hold.location,
            "http://127.0.0.1/0/clip.mkv",
            "/copy/a.spx",
          ]);
        }
        final waits = [...bench.waits];
        final offers = [...offered];
        bench.release(hold.error);
        await first;
        await pumpEventQueue();
        // It goes no step further, and asks the user nothing.
        expect(bench.waits, waits);
        expect(offered, offers);
        expect(signIns, isEmpty);
      }

      void expectNothingOfIt() {
        expect(player.videoOpen, isFalse);
        expect(player.buffering.value, isNull);
        expect(player.streamLoading.value, isFalse);
        expect(bench.audio.seeks, isEmpty);
        expect(bench.video.seeks, isEmpty);
        expect(bench.video.subtitleFiles, isEmpty);
        expect(bench.remote.listed, isEmpty);
        expect(player.playlist.entryAt(1).duration, isNull);
        expect(reported, isEmpty);
        expect(unreadable, isEmpty);
      }

      test("${hold.name} gives way to the track chosen meanwhile", () async {
        await start();
        final eq = player.preamp;
        final before = bench.audio.played.length;

        await player.playIndex(2);
        final seen = [...bench.seen];
        await letGo();

        expect(bench.audio.played.skip(before), [c]);
        expect(player.playlist.current, 2);
        expect(bench.now, _playing());
        // The one left behind says nothing more.
        expect(bench.seen, seen);
        expect(player.preamp, eq);
        expectNothingOfIt();
      });

      test("${hold.name} gives way to a stop", () async {
        await start();
        final eq = player.preamp;
        final audio = [...bench.audio.played];
        final video = [...bench.video.played];

        player.stop();
        final seen = [...bench.seen];
        await letGo();

        expect(bench.audio.played, audio);
        expect(bench.video.played, video);
        expect(player.playlist.current, 1);
        expect(bench.now, _stopped);
        expect(bench.seen, seen);
        expect(player.preamp, eq);
        expectNothingOfIt();
      });
    }

    test("the genre of its preset has no preset applied yet", () async {
      player.setEqAuto(true);
      await add([share, b]);
      player.playlist.entryAt(0).genres = const ["Rock"];
      bench.hold(Wait.tags, after: 1);
      final first = player.playIndex(0);
      await pumpEventQueue();
      expect(bench.reached, isTrue);

      await player.playIndex(1);
      bench.release();
      await first;

      expect(player.preamp, Equalizer.neutral);
      expect(player.eqBands, everyElement(Equalizer.neutral));
      // Left alone, it is applied.
      await player.playIndex(0);
      expect(player.eqBands, isNot(everyElement(Equalizer.neutral)));
    });

    test("the offer to resume gives way to the track chosen "
        "meanwhile", () async {
      await add([share, b]);
      player.resumeOffer = (entry) async {
        offered.add(entry.location);
        await bench.pass(Wait.tags);
        return const Duration(seconds: 30);
      };
      // The tags are read before the offer is made.
      bench.hold(Wait.tags, after: 1);
      final first = player.playIndex(0);
      await pumpEventQueue();
      expect(offered, [share]);

      await player.playIndex(1);
      final waits = [...bench.waits];
      bench.release();
      await first;
      expect(bench.waits, waits);

      expect(bench.audio.played, [b]);
      expect(bench.audio.seeks, isEmpty);
      expect(bench.now, _playing());
      expect(bench.remote.fetched, isEmpty);
    });

    for (final answer in ShareSignIn.values) {
      test("its sign-in, answered with ${answer.name}, gives way to the "
          "track chosen meanwhile", () async {
        await add([share, b, c]);
        SourceLocation.shareResolver = (_) async =>
            throw const RemoteAuthException("none saved");
        SourceLocation.shareSignIn =
            (location, error, {required isWanted, required onChecking}) async {
              onChecking(checking: true);
              await bench.pass(Wait.resolver);
              onChecking(checking: false);
              return answer;
            };
        bench.hold(Wait.resolver);
        final first = player.playIndex(0);
        await pumpEventQueue();
        expect(player.streamLoading.value, isTrue);

        await player.playIndex(1);
        expect(player.streamLoading.value, isFalse);
        bench.seen.clear();
        bench.release();
        await first;
        await pumpEventQueue();

        expect(bench.audio.played, [b]);
        expect(bench.now, _playing());
        expect(bench.seen, isEmpty);
        expect(unreadable, isEmpty);
      });
    }

    test("its copy shows no more progress once another is chosen", () async {
      await add([share, b]);
      bench.hold(Wait.fetch);
      final first = player.playIndex(0);
      await pumpEventQueue();
      final progress = bench.remote.onProgress!;
      progress(const RemoteProgress(1, 10, Duration(seconds: 1)));
      expect(player.buffering.value!.received, 1);

      await player.playIndex(1);
      // What was shown stays until the next copy or a stop.
      expect(player.buffering.value!.received, 1);
      progress(const RemoteProgress(10, 10, Duration(seconds: 2)));
      expect(player.buffering.value!.received, 1);

      bench.release();
      await first;
      expect(bench.audio.played, [b]);
      expect(player.buffering.value!.received, 1);
      player.stop();
      expect(player.buffering.value, isNull);
    });

    for (final (what, wait) in [
      ("the files beside it", Wait.neighbours),
      ("the copy of its subtitles", Wait.fetch),
    ]) {
      test("$what, a video that plays gives way to the next", () async {
        await add([shareClip, b]);
        player.resumeOffer = null;
        bench.hold(wait);
        await player.playIndex(0);
        await pumpEventQueue();
        expect(bench.reached, isTrue);
        expect(player.videoOpen, isTrue);

        await player.playIndex(1);
        final fetched = [...bench.remote.fetched];
        bench.release();
        await pumpEventQueue();

        expect(bench.remote.fetched, fetched);
        expect(bench.video.subtitleFiles, isEmpty);
        expect(bench.audio.played, [b]);
        expect(player.videoOpen, isFalse);
      });
    }

    test("the audio engine gives way to the last of several", () async {
      await add([a, b, c]);
      bench.hold(Wait.audioPlay);
      final first = player.playIndex(0);
      await pumpEventQueue();
      final second = player.playIndex(1);
      final third = player.playIndex(2);
      await Future.wait([second, third]);
      bench.release();
      await first;
      await pumpEventQueue();

      expect(player.playlist.current, 2);
      expect(bench.now, _playing());
      expect(bench.audio.played.last, c);
      expect(
        [
          for (final entry in player.playlist.entries) entry.duration,
        ],
        [null, null, PlayerBench.length],
      );
    });
  });

  test("while a track is started, the place of the one before is not taken "
      "for its own", () async {
    final reported = <(String, Duration)>[];
    player
      ..keepsPlace = ((_) => true)
      ..progressReporter = (entry, at, length, {required finished}) {
        reported.add((entry.location, at));
      };
    await add([a, b, c]);
    // The one to come is shorter than where the first one is.
    bench.playlist.updateEntry(
      bench.playlist.entryAt(1),
      duration: const Duration(seconds: 30),
    );
    await playInto(0, 50);
    bench.hold(Wait.audioPlay);
    final second = player.playIndex(1);
    await pumpEventQueue();
    bench.seen.clear();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(bench.audio.played, [a, b]);
    expect(bench.seen, isEmpty);
    player.stop();
    expect(reported, [(a, const Duration(seconds: 50))]);
    bench.release();
    await second;
  });

  test("a track that ends after another was chosen moves nothing on", () async {
    await add([a, b, c]);
    await player.playIndex(0);
    final finish = bench.audio.finish;
    await player.playIndex(1);
    finish();
    await pumpEventQueue();
    expect(bench.audio.played, [a, b]);
  });

  test("a track chosen while onUnreadable asks is not skipped", () async {
    bench.unplayable.add(a);
    await add([a, b, c]);
    player.onUnreadable = (entry, index) async {
      await bench.pass(Wait.tags);
      return false;
    };
    bench.hold(Wait.tags);
    await player.playIndex(0);
    expect(bench.reached, isTrue);
    await player.playIndex(1);
    bench.release();
    await pumpEventQueue();
    expect(bench.audio.played, [a, b]);
    expect(player.playlist.current, 1);
  });
}
