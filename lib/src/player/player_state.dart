import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart";

import "equalizer_control.dart";
import "loading_notice.dart";
import "play_order.dart";
import "playback_clock.dart";
import "playback_options.dart";
import "playback_outputs.dart";
import "playback_transport.dart";
import "player_delegates.dart";
import "player_layout_delegate.dart";
import "player_parts.dart";
import "progress_tracker.dart";
import "track_opener.dart";
import "track_starter.dart";
import "track_titles.dart";
import "unplayable_tracks.dart";
import "volume_control.dart";
import "window_layout.dart";

/// The player as the app sees it, mirroring the flags tracked by the original
/// main window. It holds no state: its parts do the work, and it tells its
/// listeners when one of them changed.
class PlayerState extends ArcaneService
    with
        OutputsDelegate,
        VolumeDelegate,
        ClockDelegate,
        OrderDelegate,
        TitlesDelegate,
        EqualizerDelegate,
        StarterDelegate,
        UnplayableDelegate,
        ProgressDelegate,
        OptionsDelegate,
        LayoutDelegate {
  /// A player made of [_parts], which it disposes of.
  PlayerState(this._parts) {
    for (final part in _told) {
      part.addListener(notifyListeners);
    }
  }

  static const String _module = "PlayerState";

  final PlayerParts _parts;

  /// The parts whose changes this player's listeners hear of.
  List<Listenable> get _told => [
    equalizer,
    volumeControl,
    clock,
    order,
    transport,
    outputs,
    options,
    layout,
    playlist,
  ];

  @override
  Playlist get playlist => _parts.playlist;

  @override
  PlaybackOutputs get outputs => _parts.outputs;

  @override
  VolumeControl get volumeControl => _parts.volumeControl;

  @override
  PlaybackClock get clock => _parts.clock;

  @override
  PlayOrder get order => _parts.order;

  @override
  TrackTitles get titles => _parts.titles;

  @override
  EqualizerControl get equalizer => _parts.equalizer;

  @override
  TrackStarter get starter => _parts.starter;

  @override
  UnplayableTracks get unplayable => _parts.unplayable;

  @override
  ProgressTracker get progress => _parts.progress;

  @override
  PlaybackOptions get options => _parts.options;

  @override
  WindowLayout get layout => _parts.layout;

  /// Opens an entry, wherever it is.
  TrackOpener get opener => _parts.opener;

  /// Whether a track is still loading.
  LoadingNotice get loading => _parts.loading;

  /// Plays, pauses and stops, and moves between tracks.
  PlaybackTransport get transport => _parts.transport;

  /// How the copy of the track being fetched from a network share is
  /// coming along ([TrackOpener.buffering]).
  ValueNotifier<RemoteProgress?> get buffering => opener.buffering;

  /// Whether a track that is not on this machine is still loading
  /// ([LoadingNotice.isLoading]).
  ValueListenable<bool> get streamLoading => loading.isLoading;

  /// Sends the track that started to the device the last one played on.
  @visibleForTesting
  VoidCallback? get castFollow => transport.castFollow;

  set castFollow(VoidCallback? value) => transport.castFollow = value;

  /// The device ended the track by itself.
  void castFinished() {
    _log("The device finished the track", "castFinished");
    transport.castFinished();
  }

  /// Pauses the playback here, as the track went to a device.
  void castStarted() {
    _log("Handing the track to a device", "castStarted");
    transport.castStarted();
  }

  /// Brings the track back here, at [at] and paused as the device had it.
  void castEnded(Duration at, bool wasPaused) {
    _log("Taking the track back from a device", "castEnded");
    transport.castEnded(at, wasPaused: wasPaused);
  }

  /// The Video window's own close (its button, the menu, Alt+V): stops a
  /// playing video too when [videoStopOnClose] is set, unless [keepPlaying]
  /// (the original's Shift), as `HideVideoWindow(1)`.
  void closeVideoWindow({bool keepPlaying = false}) {
    final stopping = videoStopOnClose && !keepPlaying && videoPlaying;
    setVideoOpen(false);
    if (stopping) stop();
  }

  @override
  bool get playing => transport.playing;

  @visibleForTesting
  set playing(bool value) => transport.playing = value;

  @override
  bool get paused => transport.paused;

  @visibleForTesting
  set paused(bool value) => transport.paused = value;

  /// The current track's length in seconds (0 when unknown).
  @override
  int get durationSec => playlist.currentEntry?.duration?.inSeconds ?? 0;

  /// The elapsed seconds the time displays show: the track's own seconds, or
  /// the real (wall-clock) seconds it has taken while the actual-time setting
  /// is on.
  @override
  int get shownElapsedSec =>
      options.actualTime ? clock.realSec.floor() : clock.elapsedSec;

  /// The remaining seconds the time displays show: the track's own seconds
  /// left, over the playback speed while the actual-time setting is on.
  @override
  int get shownRemainingSec {
    final left = durationSec - clock.elapsedSec;
    final speed = outputs.speed;
    if (!options.actualTime || speed <= 0) return left.clamp(0, 1 << 30);
    return (left / speed).floor().clamp(0, 1 << 30);
  }

  /// The track length seconds the time displays show: the track's own length,
  /// over the playback speed while the actual-time setting is on.
  @override
  int get shownDurationSec {
    final speed = outputs.speed;
    if (!options.actualTime || speed <= 0) return durationSec;
    return (durationSec / speed).floor();
  }

  /// The current track's bitrate (kbps) and sample rate (kHz), 0 when unknown.
  @override
  int get bitrate => playlist.currentEntry?.bitrate ?? 0;

  @override
  int get mixrate => (playlist.currentEntry?.sampleRate ?? 0) ~/ 1000;

  @override
  int get playIcon => transport.playIcon;

  @visibleForTesting
  set playIcon(int value) => transport.playIcon = value;

  /// The Play button ([PlaybackTransport.togglePlay]).
  @override
  void togglePlay() {
    _log("Play", "togglePlay");
    transport.togglePlay();
  }

  /// Makes entry [index] current and plays it from the start
  /// ([PlaybackTransport.playIndex]).
  @override
  Future<void> playIndex(int index, {Duration? crossfade}) {
    _log("Play an entry", "playIndex", {"index": "$index"});
    return transport.playIndex(index, crossfade: crossfade);
  }

  /// The Pause button: toggles pause while a track is playing.
  @override
  void pause() {
    _log("Pause or resume", "pause");
    transport.pause();
  }

  /// Counts the calls of [stop] ([PlaybackTransport.stopRequests]).
  ValueNotifier<int> get stopRequests => transport.stopRequests;

  @override
  void stop() {
    _log("Stop", "stop");
    transport.stop();
  }

  /// Shift+V (`BUTTON4_SHIFT`): fades the volume out, then stops.
  Future<void> fadeOutAndStop() {
    _log("Fade out and stop", "fadeOutAndStop");
    return transport.fadeOutAndStop();
  }

  /// Left/Right arrows (`FFWD5S`/`REW5S`): seek by [delta].
  @override
  void seekBy(Duration delta) =>
      clock.seekBy(delta, isActive: playing || paused);

  /// Ctrl+Z (`BUTTON1_CTRL`): the first track.
  void firstTrack() {
    _log("Go to the first track", "firstTrack");
    transport.skipTo(playlist.isEmpty ? -1 : 0);
  }

  /// Ctrl+B (`BUTTON5_CTRL`): the last track.
  void lastTrack() {
    _log("Go to the last track", "lastTrack");
    transport.skipTo(playlist.length - 1);
  }

  /// Numpad 1/3 (`JUMP10BACK`/`FWD`): ten tracks back or forward.
  void jumpTracks(int delta) {
    _log("Jump over tracks", "jumpTracks", {"delta": "$delta"});
    transport.skipTo(order.jump(delta));
  }

  /// Next/previous track: plays it when something was playing, otherwise
  /// just makes it current.
  @override
  void next() {
    _log("Go to the next track", "next");
    transport.skipTo(order.next());
  }

  @override
  void prev() {
    _log("Go to the previous track", "prev");
    transport.skipTo(order.previous());
  }

  void _log(
    @mustBeConst String message,
    String method, [
    Map<String, String>? metadata,
  ]) => Arcane.log(
    message,
    level: Level.info,
    module: _module,
    method: method,
    metadata: metadata,
  );

  @override
  void dispose() {
    transport.dispose();
    clock.dispose();
    order.dispose();
    volumeControl.dispose();
    outputs.dispose();
    titles.dispose();
    loading.dispose();
    unawaited(engine.stop());
    engine.dispose();
    video?.dispose();
    equalizer.dispose();
    options.dispose();
    layout.dispose();
    playlist.removeListener(notifyListeners);
    playlist.dispose();
    opener.dispose();
    super.dispose();
  }
}
