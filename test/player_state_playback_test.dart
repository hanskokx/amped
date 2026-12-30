import "dart:async";
import "dart:io";

import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped/src/player/subtitle_files.dart";
import "package:amped/src/player/video_engine.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "player_bench.dart";

/// "Plays" every track with a fixed length, and records the volume and the
/// seeks it is given.
class _Engine extends AudioEngine {
  final List<double> volumes = [];
  final List<Duration> seeks = [];
  int stops = 0;
  final List<String> played = [];

  /// The crossfade length each track in [played] was started with.
  final List<Duration?> fades = [];
  Duration at = Duration.zero;

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async {
    played.add(location);
    fades.add(crossfade);
    return const Duration(seconds: 100);
  }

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
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: engine,
    );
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

  group("a track started at a position", () {
    const at = Duration(seconds: 30);
    late int offers;

    setUp(() {
      offers = 0;
      player
        ..keepsPlace = ((_) => true)
        ..resumeOffer = (_) async {
          offers++;
          return null;
        };
    });

    tearDown(() => player.stop());

    String location(int index) => player.playlist.entryAt(index).location;

    test("starts at the position without asking to resume", () async {
      player.startNextAt(location(0), at);
      await player.playIndex(0);

      expect(engine.seeks, [at]);
      expect(player.elapsedSec, 30);
      expect(offers, 0);
    });

    test("is used once", () async {
      player.startNextAt(location(0), at);
      await player.playIndex(0);
      await player.playIndex(0);

      expect(engine.seeks, [at]);
      expect(offers, 1);
    });

    test("another track played first clears it", () async {
      player.startNextAt(location(0), at);
      await player.playIndex(1);
      await player.playIndex(0);

      expect(engine.seeks, isEmpty);
      expect(offers, 2);
    });

    test("a position past the end plays from the start", () async {
      player.startNextAt(location(0), const Duration(seconds: 100));
      await player.playIndex(0);

      expect(engine.seeks, isEmpty);
      expect(player.playing, isTrue);
      expect(player.elapsedSec, 0);
    });

    test("a video starts there", () async {
      final video = _Video();
      final state = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: engine,
        video: video,
      );
      addTearDown(state.stop);
      await state.playlist.add([
        (File("${dir.path}/clip.mp4")..createSync()).path,
      ]);

      state.startNextAt(state.playlist.entryAt(0).location, at);
      await state.playIndex(0);

      expect(video.seeks, [at]);
      expect(state.elapsedSec, 30);
    });

    test("the downloaded copy of a stream that fails starts there", () async {
      final failing = _FailingEngine(1);
      final state = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: failing,
      );
      addTearDown(state.stop);
      await state.playlist.add([location(0)]);
      state.downloads = _FakeDownloads(location(0), "${dir.path}/copy.mp3");

      state.startNextAt(location(0), at);
      await state.playIndex(0);
      // The retry runs in the background.
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(failing.seeks, [at]);
      expect(state.elapsedSec, 30);
    });
  });

  group("a track of a network share source", () {
    const password = "not-a-real-password";
    late _Engine audio;
    late _Video video;
    late _Remote remote;
    late MemoryInterface log;
    late PlayerState state;

    String track(String name) => SourceLocation.build("nas", name);
    String url(String name) => "smb://ann:$password@nas/Music/$name";

    setUp(() async {
      // Without the redacting interceptor: the player itself has to keep the
      // password out of what it logs.
      log = MemoryInterface(now: DateTime.now);
      Arcane.logger.reset();
      await Arcane.logger.registerInterface(log);
      addTearDown(Arcane.logger.reset);
      SourceLocation.shareResolver = (location) async =>
          url(SourceLocation.parse(location)!.itemId);
      addTearDown(() => SourceLocation.shareResolver = null);
      audio = _Engine();
      video = _Video();
      remote = _Remote();
      state = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: audio,
        video: video,
        remoteFiles: remote,
      );
    });

    test("audio is fetched and played from the copy", () async {
      await state.playlist.add([track("a.mp3")]);

      await state.playIndex(0);

      expect(remote.fetched, [url("a.mp3")]);
      // A source's login is the source's: the player never asks for one.
      expect(remote.asked, [false]);
      expect(audio.played, ["/copy/a.mp3"]);
      expect(state.playing, isTrue);
      expect(state.playlist.currentEntry!.location, track("a.mp3"));
    });

    test("audio that needs decoding is decoded from the copy", () async {
      // SMB 1 only is told by a query, after the file's extension.
      SourceLocation.shareResolver = (_) async => "${url("a.spx")}?smb=1";
      await state.playlist.add([track("a.spx")]);

      await state.playIndex(0);

      expect(video.extracted, ["/copy/a.spx"]);
      expect(audio.played, ["/copy/a.spx.wav"]);
    });

    // The same file, typed as an address or from a share source.
    for (final (kind, place) in [("typed", url), ("source's", track)]) {
      group("a $kind", () {
        late Directory copies;

        setUp(() {
          copies = Directory.systemTemp.createTempSync("share_aac");
          addTearDown(() => copies.deleteSync(recursive: true));
          remote.copies = copies.path;
        });

        void copyOf(String name, int bytes) =>
            File("${copies.path}/$name").openSync(mode: FileMode.write)
              ..truncateSync(bytes)
              ..closeSync();

        for (final name in ["song.m4a", "song.aac"]) {
          test("short $name is decoded from the copy", () async {
            copyOf(name, MediaFiles.longSystemAudioBytes);
            await state.playlist.add([place(name)]);

            await state.playIndex(0);

            expect(remote.fetched, [url(name)]);
            expect(remote.streamed, isEmpty);
            expect(video.extracted, ["${copies.path}/$name"]);
            expect(audio.played, ["${copies.path}/$name.wav"]);
            expect(video.played, isEmpty);
          });

          test("long $name plays in the video engine from the copy", () async {
            copyOf(name, MediaFiles.longSystemAudioBytes + 1);
            await state.playlist.add([place(name)]);

            await state.playIndex(0);

            expect(remote.fetched, [url(name)]);
            expect(remote.streamed, isEmpty);
            expect(video.played, ["${copies.path}/$name"]);
            expect(video.extracted, isEmpty);
            expect(audio.played, isEmpty);
            expect(state.videoOpen, isFalse);
          });
        }

        test(".m4b is streamed, whatever its size", () async {
          await state.playlist.add([place("book.m4b")]);

          await state.playIndex(0);

          expect(remote.streamed, [url("book.m4b")]);
          expect(remote.fetched, isEmpty);
          expect(video.played, ["http://127.0.0.1/0/book.m4b"]);
          expect(audio.played, isEmpty);
          expect(state.videoOpen, isFalse);
        });

        test("song is faded into, an audiobook is not", () async {
          copyOf("song.m4a", 1);
          SourceLocation.shareCheck = SourceLocation.isSource;
          addTearDown(() => SourceLocation.shareCheck = null);
          state.setCrossfade(true);
          await state.playlist.add([
            place("a.mp3"),
            place("song.m4a"),
            place("book.m4b"),
          ]);
          await state.playIndex(0);
          audio.at = const Duration(seconds: 96);
          await Future<void>.delayed(const Duration(milliseconds: 300));

          expect(state.playlist.current, 1);
          expect(audio.fades, [null, const Duration(seconds: 4)]);

          await Future<void>.delayed(const Duration(milliseconds: 300));
          expect(state.playlist.current, 1);
          expect(video.played, isEmpty);
          state.stop();
        });
      });
    }

    test("a phone's own decoder plays the copy of an .m4b", () async {
      MediaFiles.soLoudPlaysSystemAudio = true;
      addTearDown(() => MediaFiles.soLoudPlaysSystemAudio = false);
      await state.playlist.add([track("book.m4b")]);

      await state.playIndex(0);

      expect(audio.played, ["/copy/book.m4b"]);
      expect(video.played, isEmpty);
    });

    test("a phone plays a media server's .m4a with its own decoder", () async {
      MediaFiles.soLoudPlaysSystemAudio = true;
      addTearDown(() => MediaFiles.soLoudPlaysSystemAudio = false);
      SourceLocation.shareResolver = (_) async => null;
      SourceLocation.resolver = (_) async => "https://plex/song.m4a";
      addTearDown(() => SourceLocation.resolver = null);
      await state.playlist.add([track("song.m4a")]);

      await state.playIndex(0);

      expect(video.played, isEmpty);
    });

    test("a media server's .m4a is neither copied nor faded into", () async {
      SourceLocation.shareResolver = (_) async => null;
      SourceLocation.resolver = (_) async => "https://plex/song.m4a";
      addTearDown(() => SourceLocation.resolver = null);
      state.setCrossfade(true);
      await state.playlist.add([track("a.mp3"), track("song.m4a")]);
      await state.playIndex(0);
      audio.at = const Duration(seconds: 96);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(state.playlist.current, 0);

      await state.playIndex(1);

      expect(video.played, ["https://plex/song.m4a"]);
      expect(remote.fetched, isEmpty);
      expect(remote.streamed, isEmpty);
    });

    test("a media server's track that fails skips on from where it is "
        "now", () async {
      final gate = Completer<String>();
      SourceLocation.shareResolver = (_) async => null;
      SourceLocation.resolver = (_) => gate.future;
      addTearDown(() => SourceLocation.resolver = null);
      await state.playlist.add([
        track("x.mp3"),
        track("song.m4a"),
        track("b.mp3"),
      ]);
      final unreadable = <(String, int)>[];
      state.onUnreadable = (entry, index) async {
        unreadable.add((entry.location, index));
        return true;
      };
      final playing = state.playIndex(1);
      await pumpEventQueue();

      state.playlist.removeAt({0});
      gate.completeError(StateError("gone"));
      await playing;

      expect(unreadable, [(track("song.m4a"), 0)]);
    });

    test("video is streamed, with the subtitles beside it", () async {
      remote.beside = ["clip.srt"];
      await state.playlist.add([track("clip.mkv")]);

      await state.playIndex(0);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(remote.streamed, [url("clip.mkv")]);
      expect(video.played, ["http://127.0.0.1/0/clip.mkv"]);
      expect(remote.listed, [url("clip.mkv")]);
      expect(video.addedSubtitles, ["/copy/clip.srt"]);
      // The stream, the folder listing and the subtitle's copy.
      expect(remote.asked, [false, false, false]);
    });

    test("an .mp4 is a video, with its window and subtitles", () async {
      remote.beside = ["clip.srt"];
      await state.playlist.add([track("clip.mp4")]);

      await state.playIndex(0);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(remote.streamed, [url("clip.mp4")]);
      expect(video.played, ["http://127.0.0.1/0/clip.mp4"]);
      expect(state.videoOpen, isTrue);
      expect(video.addedSubtitles, ["/copy/clip.srt"]);
    });

    test("a typed share address may ask for a login", () async {
      await state.playlist.add([url("a.mp3")]);

      await state.playIndex(0);

      expect(remote.asked, [true]);
    });

    test("a playlist cleared while a fetch fails is no error", () async {
      remote
        ..failing = url("a.mp3")
        ..gate = Completer<void>();
      await state.playlist.add([track("a.mp3")]);
      final playing = state.playIndex(0);
      await pumpEventQueue();

      state.playlist.clear();
      remote.gate!.complete();

      await expectLater(playing, completes);
      expect(log.text, contains("Could not open the entry"));
      expect(state.playing, isFalse);
    });

    test("a resolver that returns null leaves the location", () async {
      SourceLocation.shareResolver = (_) async => null;
      await state.playlist.add([track("a.mp3")]);

      await state.playIndex(0);

      expect(remote.fetched, isEmpty);
      expect(audio.played, [track("a.mp3")]);
    });

    for (final (name, file) in [
      ("fetch", "a.mp3"),
      ("stream", "a.mkv"),
    ]) {
      test("a $name that fails skips on, keeping the password", () async {
        remote.failing = url(file);
        await state.playlist.add([track(file), track("b.mp3")]);

        await state.playIndex(0);
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(audio.played, ["/copy/b.mp3"]);
        expect(log.text, contains("Could not open the entry"));
        expect(log.text, isNot(contains(password)));
      });
    }

    group("whose login is refused", () {
      const newPassword = "another-fake-password";
      late String login;
      late List<(String, Object)> asked;
      late Future<ShareSignIn> Function() answer;
      late bool Function() wanted;
      late void Function({required bool checking}) check;

      setUp(() {
        login = password;
        SourceLocation.shareResolver = (location) async =>
            "smb://ann:$login@nas/Music/"
            "${SourceLocation.parse(location)!.itemId}";
        remote.refused = password;
        asked = [];
        answer = () async {
          login = newPassword;
          return ShareSignIn.signedIn;
        };
        SourceLocation.shareSignIn =
            (location, error, {required isWanted, required onChecking}) {
              asked.add((location, error));
              wanted = isWanted;
              check = onChecking;
              return answer();
            };
        addTearDown(() => SourceLocation.shareSignIn = null);
      });

      Future<void> settle() =>
          Future<void>.delayed(const Duration(milliseconds: 50));

      for (final (file, played) in [("a.mp3", true), ("a.mkv", false)]) {
        test("$file plays once the user signs in", () async {
          await state.playlist.add([track(file), track("b.mp3")]);

          await state.playIndex(0);

          expect(asked.single.$1, track(file));
          expect(asked.single.$2, isA<RemoteAuthException>());
          expect(played ? audio.played : video.played, hasLength(1));
          expect((state.playing, state.playlist.current), (true, 0));
          expect(remote.asked, everyElement(isFalse));
          expect(log.text, isNot(contains(password)));
          expect(log.text, isNot(contains(newPassword)));
        });
      }

      test("a missing password is asked for too", () async {
        SourceLocation.shareResolver = (location) async => login == password
            ? throw const RemoteAuthException("none saved")
            : url("a.mp3").replaceFirst(password, login);
        await state.playlist.add([track("a.mp3")]);

        await state.playIndex(0);

        expect(asked, hasLength(1));
        expect(audio.played, ["/copy/a.mp3"]);
      });

      test("the offer to go on is made once", () async {
        var offers = 0;
        state.resumeOffer = (_) async {
          offers++;
          return null;
        };
        await state.playlist.add([track("a.mp3")]);
        await state.playIndex(0);
        expect(offers, 1);
      });

      test("Cancel stops, and playing again asks again", () async {
        answer = () async => ShareSignIn.cancelled;
        await state.playlist.add([track("a.mp3"), track("b.mp3")]);

        await state.playIndex(0);
        await settle();

        expect(asked, hasLength(1));
        expect((state.playing, state.playlist.current), (false, 0));
        expect(audio.played, isEmpty);

        state.togglePlay();
        await settle();
        expect(asked, hasLength(2));
      });

      test("to be asked later, it stops there", () async {
        answer = () async => ShareSignIn.later;
        await state.playlist.add([track("a.mp3"), track("b.mp3")]);

        await state.playIndex(0);
        await settle();

        expect(asked, hasLength(1));
        expect((state.playing, state.playlist.current), (false, 0));
        expect(audio.played, isEmpty);
        // The player's own stop is not the user's.
        expect(state.stopRequests.value, 0);
        state.stop();
        expect(state.stopRequests.value, 1);
      });

      test("not asked, it skips on as before", () async {
        answer = () async {
          remote.refused = null;
          return ShareSignIn.unavailable;
        };
        await state.playlist.add([track("a.mp3"), track("b.mp3")]);

        await state.playIndex(0);
        await settle();

        expect(audio.played, ["/copy/b.mp3"]);
        expect(log.text, contains("Could not open the entry"));
      });

      test("refused again after signing in, it is not asked twice", () async {
        answer = () async => ShareSignIn.signedIn;
        await state.playlist.add([track("a.mp3")]);

        await state.playIndex(0);
        await settle();

        expect(asked, hasLength(1));
        expect(state.playing, isFalse);
      });

      for (final result in [ShareSignIn.signedIn, ShareSignIn.cancelled]) {
        test("a track chosen meanwhile wins over ${result.name}", () async {
          final gate = Completer<ShareSignIn>();
          answer = () => gate.future;
          final other = (File("${dir.path}/c.mp3")..createSync()).path;
          await state.playlist.add([track("a.mp3"), other]);
          final first = state.playIndex(0);
          await pumpEventQueue();
          expect(asked, hasLength(1));

          await state.playIndex(1);
          login = newPassword;
          gate.complete(result);
          await first;

          expect(audio.played, [other]);
          expect((state.playing, state.playlist.current), (true, 1));
        });
      }

      for (final result in ShareSignIn.values) {
        test("a track made current stays, after ${result.name}", () async {
          final gate = Completer<ShareSignIn>();
          answer = () => gate.future;
          await state.playlist.add([
            for (final name in ["a", "b", "c"]) track("$name.mp3"),
          ]);
          final first = state.playIndex(0);
          await pumpEventQueue();

          state.next();
          login = newPassword;
          gate.complete(result);
          await first;
          await settle();

          expect(audio.played, isEmpty);
          expect(state.playlist.current, 1);
          expect(
            log.text.contains(
              "A login was given, but another entry is current by now",
            ),
            result == ShareSignIn.signedIn,
          );
        });
      }

      test("not asked, it skips on from where the entry is now", () async {
        final gate = Completer<ShareSignIn>();
        answer = () => gate.future;
        await state.playlist.add([
          for (final name in ["x", "a", "b"]) track("$name.mp3"),
        ]);
        final unreadable = <(String, int)>[];
        state.onUnreadable = (entry, index) async {
          unreadable.add((entry.location, index));
          return true;
        };
        final first = state.playIndex(1);
        await pumpEventQueue();

        state.playlist.removeAt({0});
        gate.complete(ShareSignIn.unavailable);
        await first;

        expect(unreadable, [(track("a.mp3"), 0)]);
      });

      test("the question is wanted until another track plays", () async {
        final gate = Completer<ShareSignIn>();
        answer = () => gate.future;
        final other = (File("${dir.path}/d.mp3")..createSync()).path;
        await state.playlist.add([track("a.mp3"), other]);
        final first = state.playIndex(0);
        await pumpEventQueue();
        expect(wanted(), isTrue);

        await state.playIndex(1);
        expect(wanted(), isFalse);
        gate.complete(ShareSignIn.unavailable);
        await first;
      });

      test("says it is loading while a login is tried", () async {
        final gate = Completer<ShareSignIn>();
        answer = () => gate.future;
        await state.playlist.add([track("a.mp3")]);
        final first = state.playIndex(0);
        await pumpEventQueue();
        expect(state.streamLoading.value, isFalse);

        check(checking: true);
        expect(state.streamLoading.value, isTrue);
        check(checking: false);
        expect(state.streamLoading.value, isFalse);

        check(checking: true);
        state.stop();
        expect(state.streamLoading.value, isFalse);
        // It is not the player's business any more.
        check(checking: true);
        expect(state.streamLoading.value, isFalse);
        gate.complete(ShareSignIn.cancelled);
        await first;
      });

      test("a question that fails is an entry that can't be opened", () async {
        answer = () async {
          remote.refused = null;
          throw StateError("no dialog for smb://ann:$password@nas");
        };
        await state.playlist.add([track("a.mp3"), track("b.mp3")]);

        await state.playIndex(0);
        await settle();

        expect(audio.played, ["/copy/b.mp3"]);
        expect(log.text, contains("Could not ask for the login"));
        expect(log.text, isNot(contains(password)));
      });
    });

    test("a subtitle that fails keeps the password", () async {
      remote
        ..beside = ["clip.srt"]
        ..failing = url("clip.srt");
      await state.playlist.add([track("clip.mkv")]);

      await state.playIndex(0);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(log.text, contains("Could not look for subtitles"));
      expect(log.text, isNot(contains(password)));
    });

    test("an address that is not found skips on", () async {
      SourceLocation.shareResolver = (location) async =>
          location == track("a.mp3") ? throw StateError("gone") : null;
      await state.playlist.add([track("a.mp3"), track("b.mp3")]);

      await state.playIndex(0);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(audio.played, [track("b.mp3")]);
    });
  });

  group("a stream that fails", () {
    test("falls back to the downloaded copy", () async {
      final failing = _FailingEngine(1);
      final state = PlayerAssembly.create(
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
        final state = PlayerAssembly.create(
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
      final state = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: failing,
      );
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

  group("a device", () {
    const a = "http://radio.test/a.mp3";
    const b = "http://radio.test/b.mp3";
    const clip = "http://radio.test/clip.mp4";
    const at = Duration(seconds: 50);

    late PlayerBench bench;
    late PlayerState state;
    late BenchDevice device;
    late List<(Duration, bool)> reported;

    setUp(() {
      bench = PlayerBench();
      state = bench.player;
      device = BenchDevice();
      reported = [];
      state
        ..keepsPlace = ((_) => true)
        ..progressReporter = (entry, position, length, {required finished}) {
          reported.add((position, finished));
        };
    });

    tearDown(() => state.stop());

    /// Plays [location] here, then sends it to the device.
    Future<void> cast(List<String> locations) async {
      await bench.playlist.add(locations);
      await state.playIndex(0);
      state
        ..cast = device
        ..castStarted();
      bench
        ..seen.clear()
        ..steps.clear()
        ..audio.pauses.clear()
        ..video.pauses.clear();
    }

    /// Ends the cast as the device does it.
    void end({required bool paused}) {
      device.active = false;
      state.castEnded(at, paused);
    }

    for (final (kind, location) in [("audio", a), ("a video", clip)]) {
      test("that takes $kind pauses it here and leaves it playing", () async {
        await bench.playlist.add([location]);
        await state.playIndex(0);
        bench.seen.clear();
        state
          ..cast = device
          ..castStarted();
        expect(bench.audio.pauses, [true]);
        expect(bench.video.pauses, [true]);
        expect(bench.seen, hasLength(1));
        expect((state.playing, state.paused), (true, false));
      });

      for (final paused in [false, true]) {
        test("gives $kind back ${paused ? "paused" : "playing"}", () async {
          await cast([location]);
          end(paused: paused);

          final video = location == clip;
          final (used, idle) = video
              ? (bench.video.seeks, bench.audio.seeks)
              : (bench.audio.seeks, bench.video.seeks);
          expect(used, [at]);
          expect(idle, isEmpty);
          // At its place before it sounds.
          final engine = video ? "video" : "audio";
          expect(bench.steps, ["$engine seek 50", "$engine paused $paused"]);
          expect(bench.audio.pauses, video ? isEmpty : [paused]);
          expect(bench.video.pauses, video ? [paused] : isEmpty);
          expect(bench.audio.volumes.last, 200 / 255);
          expect(bench.video.volumes.last, 200 / 255);
          expect(reported, [(at, false)]);
          expect(bench.seen, [
            (
              playing: !paused,
              paused: paused,
              playIcon: paused ? 1 : 0,
              // The seek bar is left to the ticker.
              position: 0,
              elapsedSec: 50,
            ),
          ]);
        });
      }
    }

    test("gives a station back with nowhere to seek to", () async {
      bench.audio.length = Duration.zero;
      await cast([a]);
      end(paused: false);
      expect(bench.audio.seeks, isEmpty);
      expect(bench.audio.pauses, [false]);
      expect(reported, isEmpty);
      expect(bench.now.elapsedSec, 0);
      expect(bench.seen, hasLength(1));
      expect(state.playing, isTrue);
    });

    test("gives a station back paused", () async {
      bench.audio.length = Duration.zero;
      await cast([a]);
      end(paused: true);
      expect(bench.audio.seeks, isEmpty);
      expect(bench.audio.pauses, [true]);
      expect((state.playing, state.paused, state.playIcon), (false, true, 1));
    });

    test("that plays on after a pause here leaves the buttons "
        "paused", () async {
      await cast([a]);
      state.pause();
      bench.audio.pauses.clear();
      end(paused: false);
      expect(bench.audio.pauses, [false]);
      expect((state.playing, state.paused, state.playIcon), (false, true, 1));
    });

    test("that ends with nothing playing changes nothing", () async {
      await bench.playlist.add([a]);
      state.cast = device;
      bench.seen.clear();
      end(paused: true);
      expect(bench.seen, isEmpty);
      expect(bench.audio.volumes, isEmpty);
      expect(bench.audio.pauses, isEmpty);
    });

    test("that is stopped tells its own place first", () async {
      await cast([a]);
      bench.audio.at = const Duration(seconds: 7);
      device.position = const Duration(seconds: 42);
      state.stop();
      expect(reported, [(const Duration(seconds: 42), false)]);
      expect(device.calls, ["stop silently"]);
      expect(device.position, Duration.zero);
    });

    test("not in use, a track that is stopped tells its place first", () async {
      await bench.playlist.add([a]);
      await state.playIndex(0);
      bench.audio.at = const Duration(seconds: 42);
      state.stop();
      expect(reported, [(const Duration(seconds: 42), false)]);
      expect(bench.audio.at, Duration.zero);
    });

    for (final (kind, location) in [
      ("a video", clip),
      ("an audiobook", SourceLocation.build("books", "book.m4b")),
    ]) {
      for (final (what, leave) in <(String, void Function())>[
        ("stopped", () => state.stop()),
        ("paused", () => state.pause()),
        ("skipped", () => state.next()),
      ]) {
        test("not in use, $kind that is $what tells its place", () async {
          bench.useSources();
          addTearDown(PlayerBench.clearSources);
          await bench.playlist.add([location, a]);
          await state.playIndex(0);
          expect(bench.video.played, hasLength(1));
          bench.video.position = const Duration(seconds: 42);
          leave();
          expect(reported, [(const Duration(seconds: 42), false)]);
        });
      }
    }

    test("that finishes a track gets the next one", () async {
      await cast([a, b]);
      final counted = <String>[];
      var followed = 0;
      state
        ..playCounter = ((entry) => counted.add(entry.location))
        ..castFollow = (() => followed++);

      state.castFinished();
      await pumpEventQueue();

      expect(counted, [a]);
      expect(reported, [(PlayerBench.length, true)]);
      expect(state.playlist.current, 1);
      expect(state.playing, isTrue);
      expect(device.calls, ["hold"]);
      expect(followed, 1);
      // Here the track only keeps time.
      expect(bench.audio.played, [a, b]);
      expect(bench.audio.startVolumes, [200 / 255, 0]);
      expect(bench.audio.pauses, [true]);
      expect(bench.video.pauses, [true]);
    });

    test("that finishes the last track is let go", () async {
      await cast([a]);
      state.castFinished();
      expect(state.playing, isFalse);
      expect(device.calls, ["stop silently"]);
    });

    test("that finishes with Stop after current is let go", () async {
      await cast([a, b]);
      state
        ..toggleStopAfterCurrent()
        ..castFinished();
      await pumpEventQueue();
      expect(state.order.stopAfterCurrent, isFalse);
      expect(state.playing, isFalse);
      expect(bench.audio.played, [a]);
      expect(device.calls, ["stop silently"]);
    });

    test("keeps a stream that fails and plays its download", () async {
      final downloads = BenchDownloads(a);
      addTearDown(downloads.dispose);
      bench.unplayable.add(a);
      var followed = 0;
      state
        ..cast = device
        ..downloads = downloads
        ..castFollow = (() => followed++);
      await bench.playlist.add([a, b]);
      bench.seen.clear();

      state.startNextAt(a, at);
      bench.hold(Wait.audioPlay, after: 1);
      await state.playIndex(0);
      // The second try finds the copy.
      await pumpEventQueue();
      expect(bench.reached, isTrue);
      bench.unplayable.clear();
      bench.release();
      await pumpEventQueue();

      expect(bench.audio.played, [a, a]);
      expect(bench.audio.startVolumes, [0, 0]);
      expect(device.calls, ["hold", "hold", "seek 50"]);
      expect(followed, 1);
      expect(state.stopRequests.value, 0);
      expect(state.playlist.current, 0);
      expect((state.playing, state.elapsedSec), (true, 50));
      // The length, the start and the place: no stop in between.
      expect(bench.seen, hasLength(3));
    });

    test("is let go by a last track that can't be played", () async {
      bench.unplayable.add(b);
      final asked = <int>[];
      state.onUnreadable = (entry, index) async {
        asked.add(index);
        return true;
      };
      await cast([a, b]);
      await state.playIndex(1);
      await pumpEventQueue();

      expect(bench.audio.played, [a, b]);
      expect(device.calls, ["hold", "stop silently"]);
      expect(state.stopRequests.value, 1);
      expect(state.playing, isFalse);
      // The user is not told while casting.
      expect(asked, isEmpty);
      // It does not follow the next track any more.
      await state.playIndex(0);
      expect(device.calls, ["hold", "stop silently"]);
      expect(bench.audio.startVolumes.last, 200 / 255);
    });
  });

  group("a track that fails after another", () {
    const clip = "http://radio.test/clip.mp4";
    const song = "http://radio.test/a.mp3";
    const place = Duration(seconds: 42);
    final episode = SourceLocation.build("server", "episode.mp3");
    late PlayerBench bench;
    late List<(String, Duration)> reported;

    setUp(() {
      bench = PlayerBench()..useSources();
      reported = [];
      bench.player
        ..keepsPlace = ((_) => true)
        ..progressReporter = (entry, position, length, {required finished}) {
          reported.add((entry.location, position));
        };
    });

    tearDown(() {
      bench.player.stop();
      PlayerBench.clearSources();
    });

    /// Plays [first] up to [place], with [episode] after it, which has a known
    /// length and can't be played.
    Future<void> playFirst(String first) async {
      await bench.playlist.add([first, episode]);
      bench.playlist.updateEntry(
        bench.playlist.entryAt(1),
        duration: PlayerBench.length,
      );
      bench.unplayable.add(episode);
      await bench.player.playIndex(0);
      bench.video.position = place;
      bench.audio.at = place;
    }

    for (final (kind, first) in [("a video", clip), ("a song", song)]) {
      test("is not given the place of $kind", () async {
        await playFirst(first);
        await bench.player.playIndex(1);
        await pumpEventQueue();
        expect(bench.audio.played.last, episode);
        expect(bench.player.playing, isFalse);
        expect(reported, [(first, place)]);
      });

      test("tells its own once its download plays, after $kind", () async {
        await playFirst(first);
        final downloads = BenchDownloads(episode);
        addTearDown(downloads.dispose);
        bench.player.downloads = downloads;
        // The first try fails, and the second finds the copy.
        bench.hold(Wait.audioPlay, after: 1);
        await bench.player.playIndex(1);
        await pumpEventQueue();
        expect(bench.reached, isTrue);
        bench.unplayable.clear();
        bench.release();
        await pumpEventQueue();
        expect(reported, [(first, place)]);

        bench.audio.at = const Duration(seconds: 7);
        bench.player.stop();
        expect(reported, [
          (first, place),
          (episode, const Duration(seconds: 7)),
        ]);
      });
    }

    test("keeps the place it was left at when it is the same one", () async {
      await playFirst(song);
      bench.unplayable.add(song);
      // Where the engine is once it has failed.
      final again = bench.player.playIndex(0);
      bench.audio.at = Duration.zero;
      await again;
      await pumpEventQueue();
      expect(reported, [(song, place)]);
    });
  });

  group("disposing", () {
    const a = "http://radio.test/a.mp3";
    late PlayerBench bench;
    late List<(Duration, bool)> reported;

    setUp(() async {
      bench = PlayerBench();
      reported = [];
      bench.player
        ..keepsPlace = ((_) => true)
        ..progressReporter = (entry, position, length, {required finished}) {
          reported.add((position, finished));
        };
      await bench.playlist.add([a]);
    });

    for (final paused in [false, true]) {
      test("a player that ${paused ? "is paused" : "plays"} reports its "
          "place once, and disposes of its parts", () async {
        final device = BenchDevice()..active = false;
        bench.player.cast = device;
        await bench.player.playIndex(0);
        bench.audio.at = const Duration(seconds: 42);
        if (paused) bench.player.pause();
        reported.clear();
        final stops = bench.audio.stops;
        bench.seen.clear();
        device.calls.clear();

        bench.player.dispose();

        expect(reported, [(const Duration(seconds: 42), false)]);
        expect(bench.audio.stops, stops + 1);
        expect(bench.audio.disposals, 1);
        expect(bench.video.disposals, 1);
        expect(bench.playlist.disposals, 1);
        expect(bench.seen, isEmpty);
        // The device is not the player's: it is only no longer followed.
        expect(device.calls, isEmpty);
        final volumes = [...bench.audio.volumes];
        final system = <double>[];
        bench.player.onVolumeSet = system.add;
        device
          ..active = true
          ..volume = 0.2
          ..report();
        expect(bench.audio.volumes, volumes);
        expect(system, isEmpty);
        expect(bench.player.volume, 200);

        // Its ticker is gone too.
        bench.audio.at = const Duration(seconds: 90);
        await Future<void>.delayed(const Duration(milliseconds: 400));
        expect(reported, hasLength(1));
      });
    }

    test("a player with a video on reports the video's place", () async {
      await bench.playlist.add(["http://radio.test/clip.mp4"]);
      await bench.player.playIndex(1);
      bench.video.position = const Duration(seconds: 42);
      bench.player.dispose();
      expect(reported, [(const Duration(seconds: 42), false)]);
    });

    test("a stopped player reports nothing", () async {
      await bench.player.playIndex(0);
      bench.player.stop();
      reported.clear();
      bench.player.dispose();
      expect(reported, isEmpty);
      expect(bench.playlist.disposals, 1);
    });
  });

  group("a video", () {
    const clip = "http://radio.test/clip.mp4";
    late PlayerBench bench;
    late PlayerState state;

    setUp(() async {
      bench = PlayerBench();
      state = bench.player;
      await bench.playlist.add([clip]);
    });

    tearDown(() => state.stop());

    test("on this machine gets the subtitles beside it", () async {
      final movie = (File("${dir.path}/film.mkv")..createSync()).path;
      final subtitles = (File("${dir.path}/film.srt")..createSync()).path;
      bench.playlist.clear();
      await bench.playlist.add([movie]);

      await state.playIndex(0);
      // Looking through the folder takes real time.
      for (var i = 0; i < 500 && bench.video.subtitleFiles.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(bench.video.subtitleFiles, [subtitles]);
      expect(bench.remote.fetched, isEmpty);
    });

    test("from an address has no files beside it", () async {
      final log = MemoryInterface(now: DateTime.now);
      Arcane.logger.reset();
      await Arcane.logger.registerInterface(log);
      addTearDown(Arcane.logger.reset);
      bench.remote.beside = ["clip.srt"];

      await state.playIndex(0);
      await pumpEventQueue();

      expect(bench.video.played, [clip]);
      expect(bench.remote.listed, isEmpty);
      expect(bench.video.subtitleFiles, isEmpty);
      expect(log.text, isNot(contains("Could not look for subtitles")));
    });

    for (final (what, option, shift) in [
      ("stops with its window", true, false),
      ("plays on without its window, by the option", false, false),
      ("plays on without its window, by Shift", true, true),
    ]) {
      test(what, () async {
        state.setVideoStopOnClose(option);
        await state.playIndex(0);
        expect(state.videoOpen, isTrue);
        final stops = bench.video.stops;
        bench.seen.clear();

        state.closeVideoWindow(keepPlaying: shift);

        final stopped = option && !shift;
        expect(state.videoOpen, isFalse);
        expect(state.videoPlaying, !stopped);
        expect(bench.video.stops - stops, stopped ? 1 : 0);
        expect(state.stopRequests.value, stopped ? 1 : 0);
        // The window goes first, with the video still playing.
        expect(
          [for (final seen in bench.seen) seen.playing],
          [
            true,
            if (stopped) false,
          ],
        );
      });
    }
  });
}

/// "Plays" tracks that fail the first [failures] times, recording the
/// locations it was asked for.
class _FailingEngine extends AudioEngine {
  _FailingEngine(this.failures);

  int failures;
  final List<String> locations = [];
  final List<Duration> seeks = [];

  @override
  void seek(Duration position) => seeks.add(position);

  @override
  Duration get position => seeks.lastOrNull ?? Duration.zero;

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

/// A share whose files are "copied" and "served" without a server. The file
/// at [failing] can't be read, and says so naming its whole URL.
class _Remote extends RemoteFiles {
  final List<String> fetched = [];
  final List<String> streamed = [];
  final List<String> listed = [];
  List<String> beside = [];
  String? failing;

  /// The folder the copies are in.
  String copies = "/copy";

  /// Holds a fetch back until it completes.
  Completer<void>? gate;

  /// Whether each call might ask for a login, in turn.
  final List<bool> asked = [];

  /// The password the server no longer takes.
  String? refused;

  void _check(String location) {
    if (refused case final password? when location.contains(password)) {
      throw RemoteAuthException("Logon failure for $location");
    }
    if (location == failing) {
      throw RemoteFileException("Could not read $location");
    }
  }

  String _name(String location) => RemoteLocation.tryParse(location)!.name;

  @override
  Future<String> fetch(
    String location, {
    void Function(RemoteProgress progress)? onProgress,
    bool ask = true,
  }) async {
    fetched.add(location);
    asked.add(ask);
    await gate?.future;
    _check(location);
    return "$copies/${_name(location)}";
  }

  @override
  Future<String> stream(String location, {bool ask = true}) async {
    streamed.add(location);
    asked.add(ask);
    _check(location);
    return "http://127.0.0.1/0/${_name(location)}";
  }

  @override
  Future<List<MapEntry<String, String>>> neighbours(
    String location,
    List<String> subfolders, {
    bool ask = true,
  }) async {
    listed.add(location);
    asked.add(ask);
    final remote = RemoteLocation.tryParse(location)!;
    return [for (final name in beside) MapEntry(name, remote.sibling(name))];
  }
}

class _Video extends VideoEngine {
  final List<String> played = [];
  final List<String> extracted = [];
  final List<String> addedSubtitles = [];
  final List<Duration> seeks = [];

  @override
  bool get active => false;

  @override
  Size? get videoSize => null;

  @override
  final ValueNotifier<int?> textureId = ValueNotifier(null);

  @override
  Future<String?> extractAudio(String location) async {
    extracted.add(location);
    return "$location.wav";
  }

  @override
  Future<void> addSubtitleFiles(List<SubtitleFile> files) async =>
      addedSubtitles.addAll([for (final file in files) file.location]);

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
  }) async {
    played.add(location);
    return const Duration(minutes: 30);
  }

  @override
  Duration get position => Duration.zero;

  @override
  void setVolume(double volume) {}

  @override
  void setSpeed(double speed) {}

  @override
  void setPaused(bool paused) {}

  @override
  void seek(Duration position) => seeks.add(position);

  @override
  Future<void> stop() async {}
}
