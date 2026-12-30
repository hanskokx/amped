import "dart:async";
import "dart:io";

import "package:amped/src/player/eq_presets.dart";
import "package:amped/src/player/equalizer_control.dart";
import "package:amped/src/player/opened_track.dart";
import "package:amped/src/player/play_requests.dart";
import "package:amped/src/player/playback_outputs.dart";
import "package:amped/src/player/progress_tracker.dart";
import "package:amped/src/player/subtitle_loader.dart";
import "package:amped/src/player/track_opener.dart";
import "package:amped/src/player/track_starter.dart";
import "package:amped/src/player/volume_control.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

import "quiet_outputs.dart";
import "quiet_share.dart";

/// An audio engine that starts what it is given, and writes that down.
class _Audio extends QuietAudio {
  /// What a track's length is; null for one that can't be played.
  Duration? length = const Duration(minutes: 3);

  /// Holds a track back until it completes.
  Completer<void>? gate;

  /// Holds a stop back until it completes.
  Completer<void>? stopGate;

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async {
    calls.add("play $location");
    volumes.add(volume);
    await gate?.future;
    return length;
  }

  @override
  Future<void> stop() async {
    calls.add("stop");
    await stopGate?.future;
  }

  @override
  void setEqualizer({
    required bool enabled,
    required int preamp,
    required List<int> bands,
  }) => calls.add("preamp $preamp");
}

/// A video engine that starts what it is given, and writes that down.
class _Video extends SubtitledVideo {
  /// What a track's length is; null for one that can't be played.
  Duration? length = const Duration(minutes: 3);

  /// Where the sound of a file is decoded to; null when it can't be.
  String? sound = "/sound.wav";

  /// Holds a track, or its sound, back until it completes.
  Completer<void>? gate;

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
  }) async {
    calls.add("play $location");
    volumes.add(volume);
    await gate?.future;
    return length;
  }

  @override
  Future<String?> extractAudio(String location) async {
    calls.add("extract $location");
    await gate?.future;
    return sound;
  }
}

void main() {
  const Duration at = Duration(seconds: 30);
  const String song = "http://radio.test/a.mp3";
  const String film = "http://radio.test/a.mkv";
  final String episode = SourceLocation.build("server", "a.mp3");
  final String book = SourceLocation.build("server", "a.m4a");

  /// A file that the audio engine can't decode.
  late String encoded;
  late _Audio audio;
  late _Video video;
  late QuietShare share;
  late Playlist playlist;
  late PlayRequests requests;
  late EqualizerControl equalizer;
  late VolumeControl volume;
  late PlaybackOutputs outputs;
  late TrackStarter starter;
  late ShareSignIn Function() answer;

  /// The URL on a share that a source's items have, if any.
  String? shareUrl;

  setUp(() {
    final bool phone = MediaFiles.soLoudPlaysSystemAudio;
    MediaFiles.soLoudPlaysSystemAudio = false;
    addTearDown(() => MediaFiles.soLoudPlaysSystemAudio = phone);
    final Directory dir = Directory.systemTemp.createTempSync("starter");
    addTearDown(() => dir.deleteSync(recursive: true));
    encoded = (File("${dir.path}/a.ape")..createSync()).path;
    audio = _Audio();
    video = _Video();
    share = QuietShare();
    playlist = Playlist();
    requests = PlayRequests();
    outputs = PlaybackOutputs(audio: audio, video: video);
    volume = VolumeControl(outputs: outputs);
    final MemoryKeyValueStore store = MemoryKeyValueStore();
    equalizer = EqualizerControl(
      store: store,
      engine: audio,
      presets: EqPresets(store),
      playlist: playlist,
    );
    answer = () => ShareSignIn.unavailable;
    shareUrl = null;
    final TrackOpener opener = TrackOpener(
      remoteFiles: share,
      resolveShare: (_) async => shareUrl,
      signIn: (_, _, {required isWanted, required onChecking}) async =>
          starter.signInAnswered(answer()),
      resolveSource: (_) async => "https://server.test/a",
      video: video,
    );
    starter = TrackStarter(
      playlist: playlist,
      opener: opener,
      subtitles: SubtitleLoader(remoteFiles: share),
      equalizer: equalizer,
      outputs: outputs,
      volume: volume,
      requests: requests,
      progress: ProgressTracker(
        playlist: playlist,
        outputs: outputs,
        requests: requests,
      ),
    );
    addTearDown(() {
      equalizer.dispose();
      opener.dispose();
      volume.dispose();
      outputs.dispose();
      playlist.dispose();
    });
  });

  /// Starts entry [index], and returns the track or the failure.
  Future<Object> startAt(int index, {bool silent = false}) async {
    playlist.setCurrent(index);
    final started = await starter.start(
      playlist.entryAt(index),
      requests.begin(),
      silent: silent,
      onFinished: () {},
    );
    return started.fold<Object>(
      onSuccess: (track) => track,
      onError: (failure, _) => failure,
    );
  }

  /// Starts [location] as the only entry.
  Future<Object> start(String location, {bool silent = false}) async {
    playlist.clear();
    await playlist.add([location]);
    // The playlist is disposed of after the test, not while it reads.
    await playlist.tagsRead(playlist.entryAt(0));
    audio.calls.clear();
    return startAt(0, silent: silent);
  }

  Future<StartedTrack> started(String location, {bool silent = false}) async =>
      await start(location, silent: silent) as StartedTrack;

  /// Waits for the video engine to be told [call].
  Future<void> untilCalled(String call) async {
    while (!video.calls.contains(call)) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
  }

  Matcher failedAt(int? place) =>
      isA<StartFailed>().having((failure) => failure.place, "place", place);

  group("a route has its engine play", () {
    test("audio", () async {
      final StartedTrack track = await started(song);
      expect(track.route, TrackRoute.audio);
      expect(track.length, audio.length);
      expect(track.resumedAt, isNull);
      expect(audio.calls, ["play $song"]);
      expect(video.calls, isEmpty);
      expect(requests.isLoading, isFalse);
    });

    test("decoded audio", () async {
      expect((await started(encoded)).route, TrackRoute.decodedAudio);
      expect(video.calls, ["extract $encoded"]);
      expect(audio.calls, ["play /sound.wav"]);
    });

    test("video", () async {
      outputs.videoSoundOnly.value = true;
      expect((await started(film)).route, TrackRoute.video);
      expect(audio.calls, ["stop"]);
      expect(video.calls, ["play $film"]);
      expect(outputs.videoSoundOnly.value, isFalse);
    });

    test("video with no picture", () async {
      expect((await started(book)).route, TrackRoute.videoSoundOnly);
      expect(audio.calls, ["stop"]);
      expect(video.calls, ["play https://server.test/a"]);
      expect(outputs.videoSoundOnly.value, isTrue);
    });
  });

  test("the volume is the player's, or 0 when silent", () async {
    await started(song);
    await started(song, silent: true);
    await started(film, silent: true);
    expect(audio.volumes, [volume.localGain, 0]);
    expect(video.volumes, [0]);
  });

  test("the volume may change while the sound is decoded", () async {
    video.gate = Completer();
    final Future<Object> starting = start(encoded);
    await untilCalled("extract $encoded");
    volume.set(51);
    video.gate!.complete();
    await starting;
    expect(audio.volumes.last, 0.2);
  });

  test("a video on a share gets the subtitles beside it", () async {
    share.beside = ["a.srt"];
    await started("smb://nas/a.mkv");
    await pumpEventQueue();
    expect(video.added, hasLength(1));
    expect(share.listed.single.$2, isTrue);
  });

  test("an engine that can't play it is a failure", () async {
    audio.length = null;
    video
      ..length = null
      ..sound = null;
    for (final String location in [song, encoded, film, book]) {
      expect(await start(location), failedAt(0), reason: location);
      expect(requests.isLoading, isFalse);
    }
  });

  test("one that is not opened has no place", () async {
    share.failure = (_) => const RemoteFileException("no");
    expect(await start("smb://nas/a.mp3"), failedAt(null));
    expect(requests.isLoading, isFalse);
  });

  group("a track is superseded", () {
    /// Starts [location], which waits for [gate], and has another take over.
    Future<void> supersede(String location, Completer<void> gate) async {
      final Future<Object> starting = start(location);
      if (location == encoded) await untilCalled("extract $encoded");
      await pumpEventQueue();
      requests.begin();
      gate.complete();
      expect(await starting, isA<StartSuperseded>());
      expect(requests.isLoading, isTrue);
    }

    test("while its tags are read", () async {
      playlist.clear();
      await playlist.add([episode]);
      final Future<Object> starting = startAt(0);
      requests.begin();
      expect(await starting, isA<StartSuperseded>());
      expect(audio.calls, isEmpty);
    });

    test("while the user is asked where to start", () async {
      final Completer<Duration?> gate = Completer();
      starter.resumeOffer = (_) => gate.future;
      await supersede(episode, gate);
      expect(audio.calls, isEmpty);
    });

    test("while it is opened", () async {
      share.gate = Completer();
      await supersede("smb://nas/a.mp3", share.gate!);
      expect(audio.calls, isEmpty);
    });

    test("while the audio engine stops", () async {
      audio.stopGate = Completer();
      await supersede(film, audio.stopGate!);
      expect(video.calls, isEmpty);
    });

    test("while its sound is decoded", () async {
      video.gate = Completer();
      await supersede(encoded, video.gate!);
      expect(audio.calls, isEmpty);
    });

    test("while an engine loads it", () async {
      audio.gate = Completer();
      await supersede(song, audio.gate!);
      video.gate = Completer();
      await supersede(film, video.gate!);
    });
  });

  group("a place to start at", () {
    test("is used once", () async {
      starter.startNextAt(song, at);
      expect((await started(song)).resumedAt, at);
      expect(audio.calls, ["play $song", "seek 30"]);
      expect((await started(song)).resumedAt, isNull);
    });

    test("is where a video starts too", () async {
      starter.startNextAt(film, at);
      expect((await started(film)).resumedAt, at);
      expect(video.calls, ["play $film", "seek 30"]);
    });

    test("is cleared by another entry", () async {
      starter.startNextAt(song, at);
      await started(film);
      expect((await started(song)).resumedAt, isNull);
    });

    test("is kept for a retry", () async {
      audio.length = null;
      starter.startNextAt(song, at);
      await start(song);
      audio.length = const Duration(minutes: 3);
      starter.keepStart();
      expect((await started(song)).resumedAt, at);
    });

    test("past the end is the beginning", () async {
      starter.startNextAt(song, audio.length!);
      expect((await started(song)).resumedAt, isNull);
      expect(audio.calls, ["play $song"]);
    });

    test("is asked for only for an entry that keeps its place", () async {
      final List<String> asked = [];
      starter.resumeOffer = (entry) async {
        asked.add(entry.location);
        return at;
      };
      expect((await started(song)).resumedAt, isNull);
      expect((await started(episode)).resumedAt, at);
      starter.startNextAt(episode, Duration.zero);
      expect((await started(episode)).resumedAt, Duration.zero);
      expect(asked, [episode]);
    });
  });

  test("AUTO's preset is applied before the engine starts", () async {
    await equalizer.presets.save(
      EqPreset(name: "a.mp3", preamp: 12, bands: List.filled(10, 12)),
      autoLoad: true,
    );
    await started(episode);
    expect(audio.calls, isNot(contains("preamp 12")));
    equalizer.setAuto(true);
    await started(episode);
    expect(
      audio.calls.where((call) => call != "stop"),
      containsAllInOrder(["preamp 12", "play $episode"]),
    );
  });

  group("a login", () {
    setUp(() => playlist.add([episode, song]));

    /// Starts the first entry, whose opening fails until [then] has been called
    /// for the login.
    Future<Object> signIn(ShareSignIn given, {void Function()? then}) {
      shareUrl = "smb://nas/a.mp3";
      answer = () {
        share.failure = null;
        then?.call();
        return given;
      };
      share.failure = (_) => const RemoteFileException("no");
      return startAt(0);
    }

    test("that is given has the entry start", () async {
      expect(await signIn(ShareSignIn.signedIn), isA<StartedTrack>());
    });

    test("that is not given is declined", () async {
      expect(await signIn(ShareSignIn.cancelled), isA<StartDeclined>());
      expect(await signIn(ShareSignIn.later), isA<StartDeclined>());
    });

    test("given once another entry is current is declined", () async {
      expect(
        await signIn(
          ShareSignIn.signedIn,
          then: () => playlist.setCurrent(1),
        ),
        isA<StartDeclined>(),
      );
    });

    test("has the entry's place looked up again", () async {
      audio.length = null;
      expect(
        await signIn(
          ShareSignIn.signedIn,
          then: () => playlist.move(0, 1),
        ),
        failedAt(1),
      );
    });
  });
}
