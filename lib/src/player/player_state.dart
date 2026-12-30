import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/foundation.dart";

import "audio_engine.dart";
import "crossfade_rule.dart";
import "eq_presets.dart";
import "equalizer_control.dart";
import "loading_notice.dart";
import "play_order.dart";
import "play_requests.dart";
import "playback_clock.dart";
import "playback_options.dart";
import "playback_outputs.dart";
import "playback_transport.dart";
import "progress_tracker.dart";
import "subtitle_loader.dart";
import "track_opener.dart";
import "track_starter.dart";
import "track_titles.dart";
import "unplayable_tracks.dart";
import "video_engine.dart";
import "volume_control.dart";
import "window_layout.dart";
import "window_layout_state.dart";
import "window_layout_store.dart";

/// Playback and UI state for the player, mirroring the flags tracked by the
/// original main window. Playback goes through [AudioEngine]; the
/// tracks come from [playlist].
class PlayerState extends ArcaneService
    implements ClassicPlayer, VideoSettings, PlaybackSettings {
  PlayerState({
    required KeyValueStore store,
    bool windowShade = false,
    bool alwaysOnTop = false,
    bool videoAlwaysOnTop = false,
    bool eqOpen = false,
    bool eqShade = false,
    bool mainOpen = true,
    bool plOpen = false,
    bool plShade = false,
    bool videoOpen = false,
    bool libraryOpen = false,
    bool albumArtOpen = false,
    bool timeRemaining = false,
    double uiScale = 1.0,
    AudioEngine? engine,
    VideoEngine? video,
    Playlist? playlist,
    RemoteFiles? remoteFiles,
  }) : options = PlaybackOptions(store: store),
       layout = WindowLayout(
         store: WindowLayoutStore(store: store),
         initial: WindowLayoutState(
           windowShade: windowShade,
           alwaysOnTop: alwaysOnTop,
           videoAlwaysOnTop: videoAlwaysOnTop,
           eqOpen: eqOpen,
           eqShade: eqShade,
           mainOpen: mainOpen,
           plOpen: plOpen,
           plShade: plShade,
           videoOpen: videoOpen,
           libraryOpen: libraryOpen,
           albumArtOpen: albumArtOpen,
           timeRemaining: timeRemaining,
           uiScale: uiScale,
         ),
       ),
       playlist = playlist ?? Playlist(),
       _outputs = PlaybackOutputs(
         audio: engine ?? AudioEngine(),
         video: video,
       ) {
    final files = remoteFiles ?? RemoteFiles.shared;
    // The hooks are set after the player is built, so they are read at the
    // call.
    _opener = TrackOpener(
      remoteFiles: files,
      resolveShare: (location) async =>
          await SourceLocation.shareResolver?.call(location),
      signIn: _signIn,
      resolveSource: SourceLocation.resolve,
      video: video,
    );
    equalizer = EqualizerControl(
      store: store,
      engine: this.engine,
      presets: EqPresets(store),
      playlist: this.playlist,
    )..addListener(notifyListeners);
    _volume = VolumeControl(outputs: _outputs)..addListener(notifyListeners);
    _progress = ProgressTracker(
      playlist: this.playlist,
      outputs: _outputs,
      requests: _requests,
    );
    _starter = TrackStarter(
      playlist: this.playlist,
      opener: _opener,
      subtitles: SubtitleLoader(remoteFiles: files),
      equalizer: equalizer,
      outputs: _outputs,
      volume: _volume,
      requests: _requests,
      progress: _progress,
    );
    _unplayable = UnplayableTracks(playlist: this.playlist);
    _clock = PlaybackClock(playlist: this.playlist, outputs: _outputs)
      ..addListener(notifyListeners);
    _order = PlayOrder(playlist: this.playlist)..addListener(notifyListeners);
    _titles = TrackTitles(
      playlist: this.playlist,
      streamInfo: this.engine.streamInfo,
    );
    _loading = LoadingNotice(
      outputs: _outputs,
      buffering: buffering,
      checkingLogin: _opener.checkingLogin,
    );
    _transport = PlaybackTransport(
      playlist: this.playlist,
      outputs: _outputs,
      requests: _requests,
      clock: _clock,
      order: _order,
      starter: _starter,
      opener: _opener,
      unplayable: _unplayable,
      progress: _progress,
      volume: _volume,
      equalizer: equalizer,
      options: options,
      layout: layout,
    )..addListener(notifyListeners);
    _outputs.addListener(notifyListeners);
    options.addListener(notifyListeners);
    layout.addListener(notifyListeners);
    this.playlist.addListener(notifyListeners);
  }

  /// The engines here, and the device a track is cast to.
  final PlaybackOutputs _outputs;

  final PlayRequests _requests = PlayRequests();
  late final VolumeControl _volume;
  late final ProgressTracker _progress;
  late final PlaybackClock _clock;
  late final PlayOrder _order;
  late final TrackTitles _titles;
  late final LoadingNotice _loading;
  late final TrackOpener _opener;
  late final TrackStarter _starter;
  late final UnplayableTracks _unplayable;
  late final PlaybackTransport _transport;

  /// The equalizer's sliders and switches.
  late final EqualizerControl equalizer;

  /// How playback behaves.
  final PlaybackOptions options;

  /// Which windows are open, shaded and on top.
  final WindowLayout layout;

  /// The Equalizer presets, saved in the same store.
  EqPresets get eqPresets => equalizer.presets;

  /// How the copy of the track being fetched from a network share is
  /// coming along ([TrackOpener.buffering]).
  ValueNotifier<RemoteProgress?> get buffering => _opener.buffering;

  /// Whether a track that is not on this machine is still loading
  /// ([LoadingNotice.isLoading]).
  ValueListenable<bool> get streamLoading => _loading.isLoading;

  /// Whether what the video engine was last given is sound with no picture,
  /// such as an audiobook.
  ValueNotifier<bool> get videoSoundOnly => _outputs.videoSoundOnly;

  /// The tracks to play.
  @override
  final Playlist playlist;

  /// The audio engine (exposed so the app can start the device early).
  AudioEngine get engine => _outputs.audio;

  /// Draws video files' pictures; null when video is not available, and
  /// video files then do not play.
  VideoEngine? get video => _outputs.video;

  /// The device the video plays on, when it is sent to one (Chromecast).
  /// While it [VideoCast.active], the video here is paused and the
  /// controls act on the device.
  VideoCast? get cast => _outputs.cast;
  set cast(VideoCast? value) => _outputs.cast = value;

  /// Sends the track that started to the device the last one played on.
  VoidCallback? get castFollow => _transport.castFollow;
  set castFollow(VoidCallback? value) => _transport.castFollow = value;

  /// The device ended the track by itself.
  void castFinished() => _transport.castFinished();

  /// Whether the video plays on a device, or is moving between two.
  bool get casting => _outputs.casting;

  /// Pauses the playback here, as the track went to a device.
  void castStarted() => _transport.castStarted();

  /// Brings the track back here, at [at] and paused as the device had it.
  void castEnded(Duration at, bool wasPaused) =>
      _transport.castEnded(at, wasPaused: wasPaused);

  @override
  bool get videoAutoResume => options.videoAutoResume;

  @override
  bool get videoAutoOpen => options.videoAutoOpen;

  @override
  bool get videoAutoClose => options.videoAutoClose;

  @override
  bool get videoStopOnClose => options.videoStopOnClose;

  @override
  void setVideoAutoResume(bool value) => options.setVideoAutoResume(value);

  @override
  void setVideoAutoOpen(bool value) => options.setVideoAutoOpen(value);

  @override
  void setVideoAutoClose(bool value) => options.setVideoAutoClose(value);

  @override
  void setVideoStopOnClose(bool value) => options.setVideoStopOnClose(value);

  /// Whether the playing track is a video (`video_isVideoPlaying`).
  bool get videoPlaying => _outputs.onVideo;

  /// The Video window's own close (its button, the menu, Alt+V): stops a
  /// playing video too when [videoStopOnClose] is set, unless [keepPlaying]
  /// (the original's Shift), as `HideVideoWindow(1)`.
  void closeVideoWindow({bool keepPlaying = false}) {
    final stopping = videoStopOnClose && !keepPlaying && videoPlaying;
    setVideoOpen(false);
    if (stopping) stop();
  }

  @override
  void startVisualization() => _outputs.startVisualization();

  @override
  void stopVisualization() => _outputs.stopVisualization();

  @override
  (Float32List, Float32List)? get visualizationSamples =>
      _outputs.visualizationSamples;

  @override
  bool get playing => _transport.playing;
  set playing(bool value) => _transport.playing = value;
  @override
  bool get paused => _transport.paused;
  set paused(bool value) => _transport.paused = value;
  @override
  bool get shuffle => _order.shuffle;
  set shuffle(bool value) => _order.shuffle = value;
  @override
  bool get repeat => _order.repeat;

  /// Whether a finished track does not move on to the next one
  /// ([PlayOrder.manualAdvance]).
  bool get manualAdvance => _order.manualAdvance;
  set manualAdvance(bool value) => _order.manualAdvance = value;
  @override
  bool get eqOpen => layout.eqOpen;
  @override
  bool get eqShade => layout.eqShade;

  /// Whether the main window is shown.
  bool get mainOpen => layout.mainOpen;

  @override
  bool get plOpen => layout.plOpen;
  @override
  bool get plShade => layout.plShade;
  @override
  bool get windowShade => layout.windowShade;
  @override
  bool get alwaysOnTop => layout.alwaysOnTop;

  /// Whether the Video window alone stays on top.
  bool get videoAlwaysOnTop => layout.videoAlwaysOnTop;

  /// Whether the Video window is open.
  bool get videoOpen => layout.videoOpen;

  /// Whether the Media Library window is open.
  bool get libraryOpen => layout.libraryOpen;

  /// Whether the Album Art window is open.
  bool get albumArtOpen => layout.albumArtOpen;

  @override
  bool get timeRemaining => layout.timeRemaining;

  @override
  double get uiScale => layout.uiScale;

  /// 0..255, volume.bmp row index maps `volume * 27 / 255`.
  @override
  int get volume => _volume.volume;

  /// Whether [volume] mirrors the device's own volume
  /// ([VolumeControl.followsSystemVolume]).
  bool get followsSystemVolume => _volume.followsSystemVolume;
  set followsSystemVolume(bool value) => _volume.followsSystemVolume = value;

  /// Takes a level (0..1) the system volume changed to, without sending it
  /// back to the system.
  void systemVolumeChanged(double level) => _volume.systemChanged(level);

  /// Called with the new level (0..1) when the slider moves, to pass it on
  /// to the system volume.
  void Function(double level)? get onVolumeSet => _volume.onVolumeSet;
  set onVolumeSet(void Function(double level)? value) =>
      _volume.onVolumeSet = value;

  /// The playback rate, one of [playbackSpeeds]; 1 is normal.
  @override
  double get playbackSpeed => _outputs.speed;

  @override
  List<double> get playbackSpeeds => PlaybackOutputs.speeds;

  /// 0..256 seek position, posbar thumb maps directly.
  @override
  int get position => _clock.position;

  /// The elapsed time of the current track, in whole seconds.
  @override
  int get elapsedSec => _clock.elapsedSec;
  set elapsedSec(int value) => _clock.elapsedSec = value;

  /// The current track's length in seconds (0 when unknown).
  @override
  int get durationSec => playlist.currentEntry?.duration?.inSeconds ?? 0;

  /// The current track's bitrate (kbps) and sample rate (kHz), 0 when unknown.
  @override
  int get bitrate => playlist.currentEntry?.bitrate ?? 0;
  @override
  int get mixrate => (playlist.currentEntry?.sampleRate ?? 0) ~/ 1000;

  /// The app's version, shown after the program name; empty until read.
  String get version => _titles.version;
  set version(String value) => _titles.version = value;

  /// The program name and version, shown when there is no track.
  String get idleTitle => _titles.idleTitle;

  /// The song title shown in the main window ([TrackTitles.title]).
  @override
  String get title => _titles.title;

  @override
  int get playIcon => _transport.playIcon;
  set playIcon(int value) => _transport.playIcon = value;

  @override
  int get preamp => equalizer.preamp;

  @override
  List<int> get eqBands => equalizer.bands;

  @override
  bool get eqEnabled => equalizer.enabled;

  @override
  bool get eqAuto => equalizer.auto;

  /// Asked before a track of a remote source plays: where to start it
  /// ([TrackStarter.resumeOffer]).
  Future<Duration?> Function(PlaylistEntry entry)? get resumeOffer =>
      _starter.resumeOffer;
  set resumeOffer(Future<Duration?> Function(PlaylistEntry entry)? value) =>
      _starter.resumeOffer = value;

  /// Has the next [playIndex] of an entry at [location] start [at] that
  /// position, without asking [resumeOffer]. Playing any entry clears it.
  void startNextAt(String location, Duration at) =>
      _starter.startNextAt(location, at);

  /// Asked when a track can't be opened ([UnplayableTracks.onUnreadable]).
  Future<bool> Function(PlaylistEntry entry, int index)? get onUnreadable =>
      _unplayable.onUnreadable;
  set onUnreadable(
    Future<bool> Function(PlaylistEntry entry, int index)? value,
  ) => _unplayable.onUnreadable = value;

  /// Told where the user is in a track that keeps its place
  /// ([ProgressTracker.progressReporter]).
  void Function(
    PlaylistEntry entry,
    Duration position,
    Duration length, {
    required bool finished,
  })?
  get progressReporter => _progress.progressReporter;
  set progressReporter(
    void Function(
      PlaylistEntry entry,
      Duration position,
      Duration length, {
      required bool finished,
    })?
    value,
  ) => _progress.progressReporter = value;

  /// Told when the current track counts as played
  /// ([ProgressTracker.playCounter]).
  void Function(PlaylistEntry entry)? get playCounter => _progress.playCounter;
  set playCounter(void Function(PlaylistEntry entry)? value) =>
      _progress.playCounter = value;

  /// Whether the local file at a location keeps its place
  /// ([ProgressTracker.keepsPlace]).
  bool Function(String location)? get keepsPlace => _progress.keepsPlace;
  set keepsPlace(bool Function(String location)? value) =>
      _progress.keepsPlace = value;

  /// The offline downloads, to fall back to a downloaded copy
  /// ([UnplayableTracks.downloads]).
  DownloadService? get downloads => _unplayable.downloads;
  set downloads(DownloadService? value) => _unplayable.downloads = value;

  /// The Play button ([PlaybackTransport.togglePlay]).
  @override
  void togglePlay() => _transport.togglePlay();

  /// Makes entry [index] current and plays it from the start
  /// ([PlaybackTransport.playIndex]).
  @override
  Future<void> playIndex(int index, {Duration? crossfade}) =>
      _transport.playIndex(index, crossfade: crossfade);

  /// Has the user asked for a login the entry being opened needs.
  Future<ShareSignIn> _signIn(
    String location,
    Object error, {
    required bool Function() isWanted,
    required void Function({required bool checking}) onChecking,
  }) async {
    final answer =
        await SourceLocation.shareSignIn?.call(
          location,
          error,
          isWanted: isWanted,
          onChecking: onChecking,
        ) ??
        ShareSignIn.unavailable;
    return isWanted() ? _starter.signInAnswered(answer) : answer;
  }

  /// Whether playback stops when the current track ends (Ctrl+V,
  /// `BUTTON4_CTRL`).
  bool get stopAfterCurrent => _order.stopAfterCurrent;

  /// Switches [stopAfterCurrent].
  void toggleStopAfterCurrent() => _order.toggleStopAfterCurrent();

  @override
  bool get autoResume => options.autoResume;

  @override
  void setAutoResume(bool value) => options.setAutoResume(value);

  @override
  bool get crossfade => options.crossfade;

  @override
  void setCrossfade(bool value) => options.setCrossfade(value);

  /// How long the end of one track and the start of the next overlap when
  /// crossfading.
  static const Duration crossfadeLength = CrossfadeRule.length;

  /// How far the position may run past the track length before the track
  /// counts as finished ([PlaybackClock.overrunGrace]).
  static const Duration overrunGrace = PlaybackClock.overrunGrace;

  /// The Pause button: toggles pause while a track is playing.
  @override
  void pause() => _transport.pause();

  /// Counts the calls of [stop] ([PlaybackTransport.stopRequests]).
  ValueNotifier<int> get stopRequests => _transport.stopRequests;

  @override
  void stop() => _transport.stop();

  /// Shift+V (`BUTTON4_SHIFT`): fades the volume out, then stops.
  Future<void> fadeOutAndStop() => _transport.fadeOutAndStop();

  /// Left/Right arrows (`FFWD5S`/`REW5S`): seek by [delta].
  @override
  void seekBy(Duration delta) =>
      _clock.seekBy(delta, isActive: playing || paused);

  /// Seeks the playing track to [at] (as far as its length allows).
  void seekTo(Duration at) => _clock.seekTo(at);

  /// Up/Down arrows (`VOLUMEUP`/`DOWN`): about 2% per press.
  void volumeBy(int delta) => _volume.by(delta);

  /// Ctrl+Z / Ctrl+B (`BUTTON1_CTRL` / `BUTTON5_CTRL`): the
  /// first or last track.
  void firstTrack() => _transport.skipTo(playlist.isEmpty ? -1 : 0);

  void lastTrack() => _transport.skipTo(playlist.length - 1);

  /// Numpad 1/3 (`JUMP10BACK`/`FWD`): ten tracks back or forward.
  void jumpTracks(int delta) => _transport.skipTo(_order.jump(delta));

  /// Next/previous track: plays it when something was playing, otherwise
  /// just makes it current.
  @override
  void next() => _transport.skipTo(_order.next());

  @override
  void prev() => _transport.skipTo(_order.previous());

  @override
  void toggleShuffle() => _order.toggleShuffle();

  @override
  void toggleRepeat() => _order.toggleRepeat();

  /// What repeats: 0 nothing, 1 the playlist, -1 the track
  /// ([PlayOrder.repeatValue]).
  int get repeatValue => _order.repeatValue;
  set repeatValue(int value) => _order.repeatValue = value;

  @override
  void setVolume(int value) => _volume.set(value);

  /// Whether the volume is all the way down.
  bool get muted => _volume.muted;

  /// Mutes, or brings back the volume from before.
  void toggleMute() => _volume.toggleMute();

  /// Plays at the entry of [playbackSpeeds] closest to [value].
  @override
  void setPlaybackSpeed(double value) => _outputs.setSpeed(value);

  /// Seeks to [value] (0..256 of the track).
  @override
  void setSeek(int value) => _clock.setSeek(value);

  @override
  void setPreamp(int value) => equalizer.setPreamp(value);

  @override
  void setEqBand(int index, int value) => equalizer.setBand(index, value);

  @override
  void setEqEnabled(bool value) => equalizer.setEnabled(value);

  @override
  void setEqAuto(bool value) => equalizer.setAuto(value);

  /// Applies an EQ preset (preamp plus the 10 bands).
  void applyEq(int preamp, List<int> bands) => equalizer.apply(preamp, bands);

  @override
  ClassicVisOptions get classicVis => options.classicVis;

  /// Sets [classicVis].
  void setClassicVis(ClassicVisOptions value) => options.setClassicVis(value);

  @override
  void cycleClassicVis() => options.cycleClassicVis();

  /// Sets [eqOpen].
  void setEqOpen(bool value) => layout.setEqOpen(value);

  /// Sets [mainOpen].
  void setMainOpen(bool value) => layout.setMainOpen(value);

  /// Sets [plOpen].
  void setPlOpen(bool value) => layout.setPlOpen(value);

  /// Sets [videoOpen].
  void setVideoOpen(bool value) => layout.setVideoOpen(value);

  /// Sets [libraryOpen].
  void setLibraryOpen(bool value) => layout.setLibraryOpen(value);

  /// Sets [albumArtOpen].
  void setAlbumArtOpen(bool value) => layout.setAlbumArtOpen(value);

  @override
  void toggleTimeRemaining() => layout.toggleTimeRemaining();

  @override
  void setTimeRemaining(bool value) => layout.setTimeRemaining(value);

  @override
  void toggleWindowShade() => layout.toggleWindowShade();

  @override
  void toggleAlwaysOnTop() => layout.toggleAlwaysOnTop();

  /// Puts the Video window alone on top, or none.
  void toggleVideoAlwaysOnTop() => layout.toggleVideoAlwaysOnTop();

  /// Sets [alwaysOnTop].
  void setAlwaysOnTop(bool value) => layout.setAlwaysOnTop(value);

  @override
  void setUiScale(double value) => layout.setUiScale(value);

  /// Switches between the original size and double size.
  void toggleUiScale() => layout.toggleUiScale();

  @override
  void toggleEqShade() => layout.toggleEqShade();

  @override
  void togglePlShade() => layout.togglePlShade();

  /// Whether every window that can be shaded (main, EQ, playlist) is shaded.
  bool get allShadesShaded => layout.allShadesShaded;

  /// Shades or unshades every window that supports it.
  void toggleAllShades() => layout.toggleAllShades();

  @override
  void dispose() {
    _transport.dispose();
    _clock.dispose();
    _order.dispose();
    _volume.dispose();
    _outputs.dispose();
    _titles.dispose();
    _loading.dispose();
    unawaited(engine.stop());
    engine.dispose();
    video?.dispose();
    equalizer.dispose();
    options.dispose();
    layout.dispose();
    playlist.removeListener(notifyListeners);
    playlist.dispose();
    _opener.dispose();
    super.dispose();
  }
}
