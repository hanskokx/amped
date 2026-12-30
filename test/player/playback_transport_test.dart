import "dart:async";

import "package:amped/src/player/crossfade_rule.dart";
import "package:amped/src/player/eq_presets.dart";
import "package:amped/src/player/equalizer_control.dart";
import "package:amped/src/player/play_order.dart";
import "package:amped/src/player/play_requests.dart";
import "package:amped/src/player/playback_clock.dart";
import "package:amped/src/player/playback_options.dart";
import "package:amped/src/player/playback_outputs.dart";
import "package:amped/src/player/playback_transport.dart";
import "package:amped/src/player/progress_tracker.dart";
import "package:amped/src/player/subtitle_loader.dart";
import "package:amped/src/player/track_opener.dart";
import "package:amped/src/player/track_starter.dart";
import "package:amped/src/player/unplayable_tracks.dart";
import "package:amped/src/player/volume_control.dart";
import "package:amped/src/player/window_layout.dart";
import "package:amped/src/player/window_layout_state.dart";
import "package:amped/src/player/window_layout_store.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

import "quiet_outputs.dart";
import "quiet_share.dart";

/// An audio engine that plays all but [broken], and writes down what it is
/// given.
class _Audio extends QuietAudio {
  static const Duration length = Duration(minutes: 3);

  final Set<String> broken = {};
  final List<String> played = [];
  final List<Duration?> fades = [];

  /// Reports the end of each track in [played].
  final List<VoidCallback> ends = [];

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
    ends.add(onFinished);
    position = Duration.zero;
    return broken.contains(location) ? null : length;
  }

  @override
  Future<void> stop() async => calls.add("stop");
}

void main() {
  const String a = "http://radio.test/a.mp3";
  const String b = "http://radio.test/b.mp3";
  const String c = "http://radio.test/c.mp3";
  final String shared = SourceLocation.build("server", "a.mp3");

  late _Audio audio;
  late QuietShare share;
  late Playlist playlist;
  late PlayRequests requests;
  late PlayOrder order;
  late PlaybackOptions options;
  late PlaybackOutputs outputs;
  late UnplayableTracks unplayable;
  late TrackStarter starter;
  late PlaybackTransport transport;
  late int notified;

  /// Answers the question for a login.
  late Future<ShareSignIn> Function() answer;

  /// Whether the login that was asked for last is still wanted.
  late bool Function() signInWanted;

  setUp(() async {
    audio = _Audio();
    share = QuietShare();
    playlist = Playlist();
    requests = PlayRequests();
    order = PlayOrder(playlist: playlist);
    outputs = PlaybackOutputs(audio: audio, video: null);
    unplayable = UnplayableTracks(playlist: playlist);
    answer = () async => ShareSignIn.unavailable;
    final MemoryKeyValueStore store = MemoryKeyValueStore();
    options = PlaybackOptions(store: store);
    final WindowLayout layout = WindowLayout(
      store: WindowLayoutStore(store: store),
      initial: const WindowLayoutState(),
    );
    final VolumeControl volume = VolumeControl(outputs: outputs);
    final EqualizerControl equalizer = EqualizerControl(
      store: store,
      engine: audio,
      presets: EqPresets(store),
      playlist: playlist,
    );
    final TrackOpener opener = TrackOpener(
      remoteFiles: share,
      resolveShare: (_) async => "smb://nas/a.mp3",
      signIn: (_, _, {required isWanted, required onChecking}) async {
        signInWanted = isWanted;
        final ShareSignIn given = await answer();
        return isWanted() ? starter.signInAnswered(given) : given;
      },
      resolveSource: (location) async => location,
      video: null,
    );
    final ProgressTracker progress = ProgressTracker(
      playlist: playlist,
      outputs: outputs,
      requests: requests,
    );
    final PlaybackClock clock = PlaybackClock(
      playlist: playlist,
      outputs: outputs,
      interval: const Duration(milliseconds: 2),
    );
    starter = TrackStarter(
      playlist: playlist,
      opener: opener,
      subtitles: SubtitleLoader(remoteFiles: share),
      equalizer: equalizer,
      outputs: outputs,
      volume: volume,
      requests: requests,
      progress: progress,
    );
    transport = PlaybackTransport(
      playlist: playlist,
      outputs: outputs,
      requests: requests,
      clock: clock,
      order: order,
      starter: starter,
      opener: opener,
      unplayable: unplayable,
      progress: progress,
      volume: volume,
      equalizer: equalizer,
      options: options,
      layout: layout,
    );
    notified = 0;
    transport.addListener(() => notified++);
    addTearDown(() async {
      transport.dispose();
      // The playlist may still be reading tags.
      await pumpEventQueue();
      clock.dispose();
      order.dispose();
      volume.dispose();
      outputs.dispose();
      equalizer.dispose();
      options.dispose();
      layout.dispose();
      opener.dispose();
      playlist.dispose();
    });
  });

  /// Lets the clock tick a few times.
  Future<void> ticks() =>
      Future<void>.delayed(const Duration(milliseconds: 40));

  void expectStopped() => expect(
    (transport.playing, transport.paused, transport.playIcon),
    (false, false, 2),
  );

  void expectPlaying(String location) {
    expect(
      (transport.playing, transport.paused, transport.playIcon),
      (true, false, 0),
    );
    expect(playlist.currentEntry?.location, location);
    expect(audio.played.last, location);
  }

  test("each call notifies once", () async {
    await playlist.add([a, b]);

    Future<void> once(FutureOr<void> Function() call) async {
      notified = 0;
      await call();
      await pumpEventQueue();
      expect(notified, 1);
    }

    await once(() => transport.playIndex(0));
    await once(transport.pause);
    await once(transport.togglePlay);
    await once(() => transport.skipTo(1));
    await once(transport.castStarted);
    await once(() => transport.castEnded(Duration.zero, wasPaused: true));
    await once(transport.stop);
    notified = 0;
    transport
      ..pause()
      ..castEnded(Duration.zero, wasPaused: true)
      ..skipTo(-1)
      ..skipTo(0);
    expect(notified, 0);
    expect(playlist.current, 0);
  });

  group("a track that does not start", () {
    test("is moved on from when it can't be played", () async {
      await playlist.add([a, b]);
      audio.broken.add(a);
      await transport.playIndex(0);
      await pumpEventQueue();
      expectPlaying(b);
      // The stop, and the track after it.
      expect(notified, 2);
    });

    test("stops when it is the last one", () async {
      await playlist.add([a]);
      audio.broken.add(a);
      await transport.playIndex(0);
      await pumpEventQueue();
      expectStopped();
      expect(audio.played, [a]);
    });

    test("stays when the app dealt with it", () async {
      await playlist.add([a, b]);
      audio.broken.add(a);
      unplayable.onUnreadable = (_, _) async => true;
      await transport.playIndex(0);
      await pumpEventQueue();
      expectStopped();
      expect(audio.played, [a]);
    });

    test("changes nothing when another took its place", () async {
      await playlist.add([a, b]);
      final Future<void> first = transport.playIndex(0);
      await transport.playIndex(1);
      await first;
      expectPlaying(b);
      expect(audio.played, [b]);
      expect(notified, 1);
    });
  });

  group("a login that is asked for", () {
    setUp(() async {
      await playlist.add([shared, b, c]);
      await playlist.tagsRead(playlist.entryAt(0));
      share.failure = (_) => const RemoteFileException("no");
    });

    test("and declined stops there, without a stop asked for", () async {
      answer = () async => ShareSignIn.cancelled;
      await transport.playIndex(0);
      await pumpEventQueue();
      expectStopped();
      expect(audio.played, isEmpty);
      expect(transport.stopRequests.value, 0);
    });

    test("while the entry moves goes on from its new place", () async {
      answer = () async {
        playlist.move(0, 1);
        return ShareSignIn.unavailable;
      };
      await transport.playIndex(0);
      await pumpEventQueue();
      expectPlaying(c);
      expect(audio.played, [c]);
    });

    test("while the entry is removed does not play it", () async {
      answer = () async {
        playlist.removeAt({0});
        share.failure = null;
        return ShareSignIn.signedIn;
      };
      await transport.playIndex(0);
      await pumpEventQueue();
      expectStopped();
      expect(audio.played, isEmpty);
    });

    test("is given up by a stop", () async {
      final Completer<ShareSignIn> asked = Completer();
      answer = () => asked.future;
      final Future<void> playing = transport.playIndex(0);
      await pumpEventQueue();
      expect(signInWanted(), isTrue);
      transport.stop();
      expect(signInWanted(), isFalse);
      expect(transport.stopRequests.value, 1);
      share.failure = null;
      asked.complete(ShareSignIn.signedIn);
      await playing;
      expectStopped();
      expect(audio.played, isEmpty);
    });
  });

  test("an overrun and the engine's own end move on once", () async {
    await playlist.add([a, b, c]);
    await transport.playIndex(0);
    audio.position = _Audio.length + PlaybackClock.overrunGrace;
    await ticks();
    audio.ends.first();
    await pumpEventQueue();
    expectPlaying(b);
    expect(audio.played, [a, b]);
  });

  test("stop after current stops at the end, once", () async {
    await playlist.add([a, b]);
    order.stopAfterCurrent = true;
    await transport.playIndex(0);
    transport.castFinished();
    expectStopped();
    expect(order.stopAfterCurrent, isFalse);
  });

  group("a crossfade", () {
    setUp(() async {
      await playlist.add([a, b]);
      options.setCrossfade(true);
      await transport.playIndex(0);
    });

    test("starts the next track over what is left", () async {
      audio.position = _Audio.length - const Duration(seconds: 4);
      await ticks();
      expectPlaying(b);
      expect(audio.fades, [null, const Duration(seconds: 4)]);
    });

    test("is decided once for a track", () async {
      order.stopAfterCurrent = true;
      audio.position = _Audio.length - CrossfadeRule.length;
      await ticks();
      order.stopAfterCurrent = false;
      await ticks();
      expectPlaying(a);
      expect(audio.played, [a]);
    });
  });
}
