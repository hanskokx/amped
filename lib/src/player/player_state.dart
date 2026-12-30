import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/foundation.dart";

import "audio_engine.dart";
import "eq_presets.dart";
import "equalizer_control.dart";
import "play_requests.dart";
import "playback_options.dart";
import "playback_outputs.dart";
import "progress_tracker.dart";
import "subtitle_files.dart";
import "video_engine.dart";
import "volume_control.dart";
import "window_layout.dart";
import "window_layout_state.dart";
import "window_layout_store.dart";

/// [d] as `m:ss`, or `h:mm:ss` from an hour up.
@visibleForTesting
String formatTrackLength(Duration d) {
  final s = d.inSeconds;
  final ss = (s % 60).toString().padLeft(2, "0");
  if (s < 3600) return "${s ~/ 60}:$ss";
  return "${s ~/ 3600}:${(s ~/ 60 % 60).toString().padLeft(2, "0")}:$ss";
}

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
       _remoteFiles = remoteFiles ?? RemoteFiles.shared,
       _outputs = PlaybackOutputs(
         audio: engine ?? AudioEngine(),
         video: video,
       ) {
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
    _outputs.addListener(notifyListeners);
    options.addListener(notifyListeners);
    layout.addListener(notifyListeners);
    this.playlist.addListener(notifyListeners);
    this.engine.streamInfo.addListener(_streamInfoChanged);
    this.engine.loading.addListener(_engineLoadingChanged);
    buffering.addListener(_bufferingChanged);
  }

  /// The engines here, and the device a track is cast to.
  final PlaybackOutputs _outputs;

  final PlayRequests _requests = PlayRequests();
  late final VolumeControl _volume;
  late final ProgressTracker _progress;

  /// The equalizer's sliders and switches.
  late final EqualizerControl equalizer;

  /// How playback behaves.
  final PlaybackOptions options;

  /// Which windows are open, shaded and on top.
  final WindowLayout layout;

  /// The Equalizer presets, saved in the same store.
  EqPresets get eqPresets => equalizer.presets;

  /// Copies the tracks on network shares to this machine to play them.
  final RemoteFiles _remoteFiles;

  /// How the copy of the track being fetched from a network share is
  /// coming along; null when nothing is being fetched.
  final ValueNotifier<RemoteProgress?> buffering = ValueNotifier(null);

  /// When [buffering] was last updated, so it changes a few times a second.
  final Stopwatch _bufferingClock = Stopwatch();

  /// Whether a track that is not on this machine is still loading — a URL
  /// downloading, a live stream connecting — so a simple notice can say the
  /// audio has not started yet. False while casting, while one track
  /// crosses over into the next, and while [buffering] tells how a copy
  /// from a network share is coming along, which says more.
  final ValueNotifier<bool> streamLoading = ValueNotifier(false);

  /// Whether what the video engine was last given is sound with no picture,
  /// such as an audiobook.
  ValueNotifier<bool> get videoSoundOnly => _outputs.videoSoundOnly;

  /// Whether the login of the share source being played from is being tried on
  /// the server, which can take a while too.
  bool _checkingLogin = false;

  void _setCheckingLogin({required bool checking}) {
    if (_checkingLogin == checking) return;
    _checkingLogin = checking;
    _engineLoadingChanged();
  }

  /// Merges the engine's [AudioEngine.loading] with what the player knows:
  /// a cast, a crossfade and the detailed [buffering] progress each take
  /// the place of the simple notice.
  void _engineLoadingChanged() {
    streamLoading.value =
        (engine.loading.value || _checkingLogin) &&
        !casting &&
        !engine.crossfading &&
        buffering.value == null;
  }

  /// The detailed progress of a network-share copy takes the place of the
  /// simple notice while it runs.
  void _bufferingChanged() {
    if (buffering.value != null) streamLoading.value = false;
  }

  /// The entry of the station whose song title is shown, if any.
  PlaylistEntry? _streamEntry;

  /// Shows what a playing station says about itself: its `StreamTitle` is
  /// the song title in the main window (the playlist keeps the entry's own
  /// title, the station's name), and its bitrate and sample rate light the
  /// kbps and kHz displays. The song title goes when the station stops.
  void _streamInfoChanged() {
    final info = engine.streamInfo.value;
    final entry = playlist.currentEntry;
    final playingEntry =
        info != null && entry != null && entry.location == info.location
        ? entry
        : null;
    final previous = _streamEntry;
    if (previous != null && !identical(previous, playingEntry)) {
      playlist.clearStreamTitle(previous);
    }
    _streamEntry = playingEntry;
    if (playingEntry == null) return;
    playlist.updateStreamEntry(
      playingEntry,
      title: info!.title,
      bitrate: info.bitrate,
      sampleRate: info.sampleRate,
    );
  }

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
  VoidCallback? castFollow;

  /// Whether the next track to start goes to the device the last one did.
  bool _castFollow = false;

  /// The device ended the track by itself.
  void castFinished() => _onTrackFinished(_requests.current);

  /// Whether the video plays on a device, or is moving between two.
  bool get casting => _outputs.casting;

  /// Pauses the playback here, as the track went to a device.
  void castStarted() {
    engine.setPaused(true);
    video?.setPaused(true);
    notifyListeners();
  }

  /// Brings the track back here, at [at] and paused as the device had it.
  void castEnded(Duration at, bool wasPaused) {
    if (!(playing || paused)) return;
    final video = this.video;
    _outputs.setVolume(_volume.localGain);
    // A station has no position to go back to.
    final length = playlist.currentEntry?.duration ?? Duration.zero;
    final seekTo = length > Duration.zero ? at : null;
    if (video != null && video.active) {
      if (seekTo != null) video.seek(seekTo);
      video.setPaused(wasPaused);
    } else {
      if (seekTo != null) engine.seek(seekTo);
      engine.setPaused(wasPaused);
    }
    if (seekTo != null) {
      elapsedSec = at.inSeconds;
      _progress.report(at: seekTo);
    }
    // Paused at the device, or dropped by it: the buttons say so too.
    if (wasPaused && playing) {
      playing = false;
      paused = true;
      playIcon = 1;
      _stopTicker();
    }
    notifyListeners();
  }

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

  /// Unloads the playing video, closing the Video window with it when
  /// [videoAutoClose] is set (`VideoClose`).
  void _closeVideo() {
    final video = this.video;
    if (video == null) return;
    final wasPlaying = video.active;
    unawaited(video.stop());
    if (wasPlaying && videoAutoClose) setVideoOpen(false);
  }

  @override
  void startVisualization() => _outputs.startVisualization();

  @override
  void stopVisualization() => _outputs.stopVisualization();

  @override
  (Float32List, Float32List)? get visualizationSamples =>
      _outputs.visualizationSamples;

  @override
  bool playing = false;
  @override
  bool paused = false;
  @override
  bool shuffle = false;
  @override
  bool repeat = false;

  /// Manual playlist advance (`config_pladv` off): a finished track does
  /// not move on to the next one. With [repeat] on it plays again, which
  /// is the classic player's "repeat track" (PlayQueue.cpp).
  bool manualAdvance = false;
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
  int position = 0;

  /// The elapsed time of the current track, in whole seconds.
  @override
  int elapsedSec = 0;

  /// The current track's length in seconds (0 when unknown).
  @override
  int get durationSec => playlist.currentEntry?.duration?.inSeconds ?? 0;

  /// The current track's bitrate (kbps) and sample rate (kHz), 0 when unknown.
  @override
  int get bitrate => playlist.currentEntry?.bitrate ?? 0;
  @override
  int get mixrate => (playlist.currentEntry?.sampleRate ?? 0) ~/ 1000;

  /// The app's version, shown after the program name; empty until read.
  String version = "";

  /// The program name and version, shown when there is no track.
  String get idleTitle => version.isEmpty ? "Amped" : "Amped $version";

  /// The song title shown in the main window: "N. Title (m:ss)" for the
  /// current entry, or [idleTitle] when the playlist is empty.
  @override
  String get title {
    final entry = playlist.currentEntry;
    if (entry == null) return idleTitle;
    final duration = entry.duration;
    final length = duration == null ? "" : " (${formatTrackLength(duration)})";
    return "${playlist.current + 1}. ${entry.playingTitle}$length";
  }

  @override
  int playIcon = 2;

  @override
  int get preamp => equalizer.preamp;

  @override
  List<int> get eqBands => equalizer.bands;

  @override
  bool get eqEnabled => equalizer.enabled;

  @override
  bool get eqAuto => equalizer.auto;

  Timer? _ticker;

  /// The location whose stream failed and fell back to its downloaded copy
  /// once already, so a copy that will not play either does not send the
  /// track round in a circle. Cleared when a track starts.
  String? _fellBackTo;

  /// Asked before a track of a remote source plays: where to start it
  /// instead of at the beginning (an episode the user left off), or null.
  /// Set by the app, which asks the user whether to continue there.
  Future<Duration?> Function(PlaylistEntry entry)? resumeOffer;

  /// Where the next [playIndex] starts, when it plays the entry at that
  /// location.
  ({String location, Duration at})? _startNext;

  /// What [_startNext] held for the entry being played, kept for the retry
  /// from its downloaded copy.
  ({String location, Duration at})? _startingAt;

  /// Has the next [playIndex] of an entry at [location] start [at] that
  /// position, without asking [resumeOffer]. Playing any entry clears it.
  void startNextAt(String location, Duration at) =>
      _startNext = (location: location, at: at);

  /// Asked when [entry], the track at the index, can't be opened. Returns
  /// whether it dealt with that (asked for the permission to read it and
  /// tried again, or told the user it is missing), so playback stops where
  /// it is rather than skipping on to tracks that fail the same way.
  Future<bool> Function(PlaylistEntry entry, int index)? onUnreadable;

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

  /// The offline downloads, to fall back to a downloaded copy when a
  /// streamed track fails to play. Set by the app once the downloads exist;
  /// null until then, and then nothing falls back.
  DownloadService? downloads;

  /// Reports where the track is: on the device while casting, and in the audio
  /// engine otherwise.
  void _reportPlace() =>
      _progress.report(at: casting ? cast!.position : engine.position);

  /// The Play button: resumes when paused, restarts the current track when
  /// playing, otherwise starts the current (or first) track. In shuffle mode
  /// with no track picked or selected yet, it starts a random track.
  @override
  void togglePlay() {
    if (paused) {
      paused = false;
      playing = true;
      playIcon = 0;
      _outputs.setPaused(false);
      _startTicker();
      notifyListeners();
      return;
    }
    if (playlist.isEmpty) return;
    if (shuffle && !playlist.hasChosenCurrent && playlist.selected.isEmpty) {
      unawaited(playIndex(playlist.randomIndex()));
      return;
    }
    unawaited(playIndex(playlist.current < 0 ? 0 : playlist.current));
  }

  /// Makes entry [index] current and plays it from the start. Unplayable
  /// entries are skipped, like the original moving on to the next title.
  ///
  /// With a [crossfade] length, the playing track fades out over it while
  /// this one fades in.
  @override
  Future<void> playIndex(int index, {Duration? crossfade}) async {
    if (index < 0 || index >= playlist.length) return;
    final startNext = _startNext;
    _startNext = null;
    // Skipping away from a track: that is where it was left.
    if (playing || paused) _reportPlace();
    final request = _requests.begin();
    _setCheckingLogin(checking: false);
    // A cast goes on with this track.
    if (casting || (cast?.connecting ?? false)) {
      _castFollow = true;
      cast!.hold();
    }
    playlist.setCurrent(index);
    final entry = playlist.currentEntry!;
    // A source track's tags are in the cache; the notification wants them.
    if (entry.isSource) await playlist.tagsRead(entry);
    if (!_requests.isCurrent(request)) return;
    _startingAt = startNext?.location == entry.location ? startNext : null;
    final resumeAt =
        _startingAt?.at ??
        (_progress.keeps(entry) ? await resumeOffer?.call(entry) : null);
    if (!_requests.isCurrent(request)) return;
    // AUTO loads the track's preset before it starts.
    if (eqAuto) {
      final preset = await equalizer.presetFor(entry);
      if (!_requests.isCurrent(request)) return;
      if (preset != null) applyEq(preset.preamp, preset.bands);
    }
    // A video plays, sound and picture, through the video engine.
    final video = this.video;
    final isVideo = Playlist.isVideo(entry.location);
    // Where the entry is in the playlist, which may change while the user is
    // asked for a login.
    var place = index;
    // A network share source's track is read from the share like any other
    // file on one. Its URL holds the login.
    String? share;
    var location = entry.location;
    // What the video engine opens.
    var videoLocation = location;
    var longAudio = false;
    var signedIn = false;
    while (true) {
      try {
        if (entry.isSource) {
          share = await SourceLocation.shareResolver?.call(entry.location);
          if (!_requests.isCurrent(request)) return;
        }
        location = videoLocation = share ?? entry.location;
        longAudio =
            video != null &&
            (!entry.isUrl || RemoteFiles.isRemote(location)) &&
            Playlist.playsInVideoEngine(entry.location);
        if (RemoteFiles.isRemote(location)) {
          // A video or audiobook on a network share is streamed from it; any
          // other track on one plays from a copy on this machine.
          final streamed = video != null && (isVideo || longAudio);
          // The files of a share are read without asking for a login: a
          // source's is asked for below, and saved to the source. A typed
          // address may ask.
          final ask = share == null;
          location = videoLocation = streamed
              ? await _remoteFiles.stream(location, ask: ask)
              : await _fetch(location, request, ask: ask);
          if (!_requests.isCurrent(request)) return;
          // The copy's size tells whether it is long.
          if (!streamed) {
            longAudio = video != null && Playlist.playsInVideoEngine(location);
          }
        }
        break;
      } on Object catch (error) {
        if (!_requests.isCurrent(request)) return;
        buffering.value = null;
        // Asked once for each time it is played.
        final answer = entry.isSource && !signedIn
            ? await _signIn(entry, request, error)
            : ShareSignIn.unavailable;
        if (!_requests.isCurrent(request)) return;
        place = _placeOf(entry);
        if (answer == ShareSignIn.unavailable) {
          _cannotOpen(entry, place, request, error);
          return;
        }
        // The next entry may want the same login, so neither a Cancel nor a
        // question put off moves on to it. Nor is another entry made current
        // meanwhile played over.
        if (answer == ShareSignIn.cancelled ||
            answer == ShareSignIn.later ||
            !identical(playlist.currentEntry, entry)) {
          _halt();
          return;
        }
        signedIn = true;
      }
    }
    // A media server's AAC (audiobooks) is played by the video engine, from
    // the address it is streamed from, with no picture. So is a long AAC
    // file, an audiobook on this machine or a network share.
    final sourceAudio =
        video != null &&
        // A phone's own decoders play it.
        !MediaFiles.soLoudPlaysSystemAudio &&
        share == null &&
        SourceLocation.playsInVideoEngine(entry.location);
    final isFile =
        !entry.isUrl || RemoteFiles.isRemote(share ?? entry.location);
    final soundInVideoEngine = sourceAudio || longAudio;
    // Formats SoLoud cannot decode are decoded to a file by media_kit, with
    // no picture: the decoded file keeps the EQ, visualizations, volume
    // and seeking working as for any track.
    final decoded =
        !isVideo &&
        !soundInVideoEngine &&
        isFile &&
        Playlist.needsDecoder(location);
    if (sourceAudio) {
      try {
        videoLocation = await SourceLocation.resolve(entry.location);
      } on Object catch (error) {
        _cannotOpen(entry, _placeOf(entry), request, error);
        return;
      }
      if (!_requests.isCurrent(request)) return;
    }
    if (isVideo || soundInVideoEngine) {
      if (video == null) {
        _requests.loaded(request);
        _skipUnplayable(place);
        return;
      }
      // Its sound does not go through SoLoud, so there is nothing to fade.
      await engine.stop();
      if (!_requests.isCurrent(request)) return;
      videoSoundOnly.value = soundInVideoEngine;
      final length = await video.play(
        videoLocation,
        volume: _castFollow ? 0 : _volume.localGain,
        speed: playbackSpeed,
        onFinished: () => _onTrackFinished(request),
      );
      _requests.loaded(request);
      if (!_requests.isCurrent(request)) return;
      if (length == null) {
        _skipUnplayable(place);
        return;
      }
      if (videoAutoOpen && !soundInVideoEngine) setVideoOpen(true);
      if (isVideo && !soundInVideoEngine) {
        unawaited(
          _addSubtitleFiles(
            share ?? entry.location,
            video,
            request,
            ask: share == null,
          ),
        );
      }
      _startedPlaying(entry, length);
      if (resumeAt != null && resumeAt < length) {
        video.seek(resumeAt);
        _resumedAt(resumeAt, length);
      }
      return;
    }
    if (decoded) {
      final sound = await video?.extractAudio(videoLocation);
      if (!_requests.isCurrent(request)) return;
      if (sound == null) {
        _requests.loaded(request);
        _skipUnplayable(place);
        return;
      }
      location = sound;
    }
    final length = await engine.play(
      location,
      volume: _castFollow ? 0 : _volume.localGain,
      speed: playbackSpeed,
      onFinished: () => _onTrackFinished(request),
      crossfade: crossfade,
    );
    _requests.loaded(request);
    if (!_requests.isCurrent(request)) return;
    if (length == null) {
      _skipUnplayable(place);
      return;
    }
    _closeVideo();
    _startedPlaying(entry, length);
    if (resumeAt != null && resumeAt < length) {
      engine.seek(resumeAt);
      _resumedAt(resumeAt, length);
    }
  }

  /// Copies the file at [location], on a network share, to this machine, and
  /// shows how that comes along while [request] is the current one. [ask] is
  /// as for [RemoteFiles.fetch].
  Future<String> _fetch(
    String location,
    int request, {
    required bool ask,
  }) async {
    _bufferingClock.reset();
    final copy = await _remoteFiles.fetch(
      location,
      ask: ask,
      onProgress: (progress) {
        if (!_requests.isCurrent(request)) return;
        final first = !_bufferingClock.isRunning;
        if (!first &&
            _bufferingClock.elapsedMilliseconds < 250 &&
            progress.received != progress.total) {
          return;
        }
        _bufferingClock
          ..reset()
          ..start();
        buffering.value = progress;
      },
    );
    if (_requests.isCurrent(request)) {
      _bufferingClock.stop();
      buffering.value = null;
    }
    return copy;
  }

  /// Has the user asked for the login that opening [entry] for [request] failed
  /// with [error] for want of, if that is what it was.
  Future<ShareSignIn> _signIn(
    PlaylistEntry entry,
    int request,
    Object error,
  ) async {
    try {
      return await SourceLocation.shareSignIn?.call(
            entry.location,
            error,
            isWanted: () => _requests.isCurrent(request),
            onChecking: ({required checking}) {
              if (_requests.isCurrent(request)) {
                _setCheckingLogin(checking: checking);
              }
            },
          ) ??
          ShareSignIn.unavailable;
    } on Object catch (failure) {
      Arcane.log(
        "Could not ask for the login of a network share",
        // An error from a share may quote its URL, password and all.
        metadata: {"error": redactError(failure)},
        level: Level.warning,
        module: "PlayerState",
      );
      if (_requests.isCurrent(request)) _setCheckingLogin(checking: false);
      return ShareSignIn.unavailable;
    }
  }

  /// Where [entry] is in the playlist now, or -1 when it was taken out.
  int _placeOf(PlaylistEntry entry) =>
      playlist.entries.indexWhere((e) => identical(e, entry));

  /// Logs that [entry], now at [index], could not be opened for [request], and
  /// moves on, unless another track has been chosen meanwhile. An [index] of
  /// -1 says that the playlist no longer holds it.
  void _cannotOpen(
    PlaylistEntry entry,
    int index,
    int request,
    Object error,
  ) {
    if (!_requests.isCurrent(request)) return;
    Arcane.log(
      "Could not open the entry",
      // An error from a share may quote its URL, password and all.
      metadata: {
        "location": redact(entry.location),
        "error": redactError(error),
      },
      level: Level.warning,
      module: "PlayerState",
    );
    _requests.loaded(request);
    // Another entry was made current without playing it: that one stays.
    if (index >= 0 && index != playlist.current) {
      stop();
      return;
    }
    _skipUnplayable(index);
  }

  /// Shows the playback as already [resumeAt] into the [length] long track.
  void _resumedAt(Duration resumeAt, Duration length) {
    _progress.resumedAt(resumeAt);
    // While casting, the ticker follows the device's position, and the app
    // sends the track there from where the player is.
    if (casting) cast!.seek(resumeAt);
    elapsedSec = resumeAt.inSeconds;
    position = (resumeAt.inMilliseconds * 256 ~/ length.inMilliseconds).clamp(
      0,
      256,
    );
    notifyListeners();
  }

  /// Shows [entry] as playing, [length] long.
  void _startedPlaying(PlaylistEntry entry, Duration length) {
    _progress.trackStarted();
    _fellBackTo = null;
    playlist.updateEntry(entry, duration: length);
    // Pick up tags changed since the file was cached.
    unawaited(playlist.refreshTags(entry));
    playing = true;
    paused = false;
    playIcon = 0;
    position = 0;
    elapsedSec = 0;
    _startTicker();
    if (_castFollow) {
      // It plays on the device; here it only keeps time.
      _castFollow = false;
      engine.setPaused(true);
      video?.setPaused(true);
      castFollow?.call();
    }
    notifyListeners();
  }

  /// Stops at entry [index], which could not be played, and moves on to
  /// the one after it — unless the stream that failed has a downloaded
  /// copy by now, which then plays from its file instead.
  void _skipUnplayable(int index) {
    if (index >= 0 && index < playlist.length) {
      final entry = playlist.entryAt(index);
      if (_fellBackTo != entry.location &&
          downloads?.localPathOf(entry.location) != null) {
        _fellBackTo = entry.location;
        _startNext = _startingAt;
        Arcane.log(
          "The stream failed; playing the downloaded copy instead",
          level: Level.info,
          module: "PlayerState",
          metadata: {"location": entry.location},
        );
        unawaited(playIndex(index));
        return;
      }
    }
    // While casting, the device waits for the next track: stopping here would
    // end the cast, and the one after it would sound on this machine.
    if (casting) {
      final next = playlist.nextIndex(shuffle: false, repeat: false);
      if (next >= 0 && next != index) {
        unawaited(playIndex(next));
      } else {
        stop();
      }
      return;
    }
    stop();
    final handler = onUnreadable;
    if (handler != null && index >= 0 && index < playlist.length) {
      final request = _requests.current;
      unawaited(
        handler(playlist.entryAt(index), index).then((handled) {
          // Another track was chosen while it asked.
          if (!_requests.isCurrent(request)) return;
          if (!handled) _playNextAfter(index);
        }),
      );
      return;
    }
    _playNextAfter(index);
  }

  void _playNextAfter(int index) {
    final next = playlist.nextIndex(shuffle: false, repeat: false);
    if (next >= 0 && next != index) unawaited(playIndex(next));
  }

  /// Whether playback stops when the current track ends (Ctrl+V,
  /// `BUTTON4_CTRL`).
  bool stopAfterCurrent = false;

  void toggleStopAfterCurrent() {
    stopAfterCurrent = !stopAfterCurrent;
    notifyListeners();
  }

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
  static const Duration crossfadeLength = Duration(seconds: 5);

  /// The request whose track already crossfaded, or was found not to, so
  /// the ticker decides only once per track.
  int _crossfadeChecked = -1;

  /// Starts the next track fading in under the end of the current one, when
  /// crossfading is on, the track is long enough, and playback goes on
  /// after it; [elapsed] and [total] are the current track's.
  bool _maybeCrossfade(Duration elapsed, Duration total) {
    final request = _requests.current;
    if (!crossfade || _crossfadeChecked == request) return false;
    if (total < crossfadeLength * 2 || elapsed < total - crossfadeLength) {
      return false;
    }
    _crossfadeChecked = request;
    if (stopAfterCurrent) return false;
    final next = _nextAfterTrack();
    if (next < 0) return false;
    // A video's sound does not pass through SoLoud, so it cannot fade. A
    // share's AAC is told apart like any file's, not like a media server's.
    final nextLocation = playlist.entryAt(next).location;
    if (Playlist.isVideo(nextLocation) ||
        (!SourceLocation.isShare(nextLocation) &&
            SourceLocation.playsInVideoEngine(nextLocation)) ||
        Playlist.playsInVideoEngine(nextLocation)) {
      return false;
    }
    // The new request supersedes the fading track's end report.
    final left = total - elapsed;
    unawaited(
      playIndex(
        next,
        crossfade: left > Duration.zero
            ? left
            : const Duration(milliseconds: 1),
      ),
    );
    return true;
  }

  /// How far the position may run past the track length before the track
  /// counts as finished although SoLoud has not said so.
  ///
  /// SoLoud streams MP3s from disk and only ends the voice once it has
  /// decoded as many frames as it counted when opening the file. When the
  /// decoder delivers fewer (for example LAME files whose encoder padding
  /// gets trimmed while streaming), the voice never ends: it plays silence
  /// and its position keeps counting up. Seeking resynchronises the count,
  /// which is why such tracks do end after a seek.
  static const Duration overrunGrace = Duration(milliseconds: 500);

  /// Called by the engine when request [request]'s track ends by itself, and
  /// by the ticker when the position has run past the track's length. Only
  /// the first call for the current request moves on.
  void _onTrackFinished(int request) {
    if (!_requests.isCurrent(request)) return;
    _progress.countPlay();
    _progress.report(finished: true);
    // Anything that follows (the next track, or a stop) supersedes this
    // request, so a second end report for the same track is ignored.
    _requests.supersede();
    if (stopAfterCurrent) {
      stopAfterCurrent = false;
      stop();
      return;
    }
    final next = _nextAfterTrack();
    if (next < 0) {
      stop();
    } else {
      unawaited(playIndex(next));
    }
  }

  /// The entry to play once the current track ends, or -1 to stop. With
  /// manual advance it is the same track in repeat, or none (PlayQueue.cpp).
  int _nextAfterTrack() => manualAdvance
      ? (repeat ? playlist.current : -1)
      : playlist.nextIndex(shuffle: shuffle, repeat: repeat);

  /// Adds the subtitle files beside the video at [location], on this machine
  /// or on a share, as tracks to choose from.
  Future<void> _addSubtitleFiles(
    String location,
    VideoEngine video,
    int request, {
    required bool ask,
  }) async {
    try {
      final List<SubtitleFile> files;
      if (RemoteFiles.isRemote(location)) {
        final remote = RemoteLocation.tryParse(location)!;
        final neighbours = await _remoteFiles.neighbours(
          location,
          subtitleFolders,
          ask: ask,
        );
        final urls = {for (final e in neighbours) e.key: e.value};
        files = [
          for (final match in matchSubtitles(
            remote.name,
            [for (final e in neighbours) e.key],
            (name) => urls[name]!,
          ))
            match.value,
        ];
      } else if (location.contains("://")) {
        return;
      } else {
        files = await localSubtitles(location);
      }
      if (files.isEmpty) return;
      final local = <SubtitleFile>[];
      for (final file in files) {
        if (!_requests.isCurrent(request)) return;
        final path = RemoteFiles.isRemote(file.location)
            ? await _remoteFiles.fetch(file.location, ask: ask)
            : file.location;
        local.add(
          SubtitleFile(
            location: path,
            title: file.title,
            language: file.language,
          ),
        );
      }
      if (!_requests.isCurrent(request)) return;
      await video.addSubtitleFiles(local);
    } on Object catch (error) {
      Arcane.log(
        "Could not look for subtitles",
        // A share's URL, and an error quoting it, hold the password.
        metadata: {
          "location": redact(location),
          "error": redactError(error),
        },
        level: Level.warning,
        module: "PlayerState",
      );
    }
  }

  /// The Pause button: toggles pause while a track is playing.
  @override
  void pause() {
    if (!playing && !paused) return;
    paused = !paused;
    playing = !paused;
    playIcon = paused ? 1 : 0;
    _outputs.setPaused(paused);
    if (paused) {
      _reportPlace();
      _stopTicker();
    } else {
      _startTicker();
    }
    notifyListeners();
  }

  /// Counts the calls of [stop], which ask for silence: a sign-in that was put
  /// off is given up then.
  final ValueNotifier<int> stopRequests = ValueNotifier(0);

  @override
  void stop() {
    stopRequests.value++;
    _halt();
  }

  /// Stops without [stop] having been asked for, as when a sign-in is put off.
  void _halt() {
    if (playing || paused) _reportPlace();
    _requests.supersede();
    _setCheckingLogin(checking: false);
    _fellBackTo = null;
    buffering.value = null;
    _castFollow = false;
    unawaited(cast?.stop(silent: true));
    unawaited(engine.stop());
    _closeVideo();
    playing = false;
    paused = false;
    position = 0;
    elapsedSec = 0;
    playIcon = 2;
    _stopTicker();
    notifyListeners();
  }

  /// Shift+V (`BUTTON4_SHIFT`): fades the volume out, then stops.
  Future<void> fadeOutAndStop() async {
    if (!playing) {
      stop();
      return;
    }
    final request = _requests.current;
    await _volume.fadeOut(isWanted: () => _requests.isCurrent(request));
    if (!_requests.isCurrent(request)) return;
    stop();
    _outputs.setVolume(_volume.localGain);
  }

  /// Left/Right arrows (`FFWD5S`/`REW5S`): seek by [delta].
  @override
  void seekBy(Duration delta) {
    final total = playlist.currentEntry?.duration;
    if (!(playing || paused) || total == null || total == Duration.zero) return;
    var target = Duration(seconds: elapsedSec) + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (target > total) target = total;
    _seek(target, total);
  }

  /// Seeks the playing track to [at] (as far as its length allows).
  void seekTo(Duration at) {
    final total = playlist.currentEntry?.duration;
    if (total == null || total <= Duration.zero) return;
    final target = at < Duration.zero
        ? Duration.zero
        : at > total
        ? total
        : at;
    _seek(target, total);
  }

  /// Up/Down arrows (`VOLUMEUP`/`DOWN`): about 2% per press.
  void volumeBy(int delta) => _volume.by(delta);

  /// Ctrl+Z / Ctrl+B (`BUTTON1_CTRL` / `BUTTON5_CTRL`): the
  /// first or last track.
  void firstTrack() => _skipTo(playlist.isEmpty ? -1 : 0);

  void lastTrack() => _skipTo(playlist.length - 1);

  /// Numpad 1/3 (`JUMP10BACK`/`FWD`): ten tracks back or forward.
  void jumpTracks(int delta) {
    if (playlist.isEmpty) return;
    _skipTo((playlist.current + delta).clamp(0, playlist.length - 1));
  }

  /// Next/previous track: plays it when something was playing, otherwise
  /// just makes it current.
  @override
  void next() => _skipTo(playlist.nextIndex(shuffle: shuffle, repeat: true));

  @override
  void prev() => _skipTo(playlist.previousIndex(shuffle: shuffle));

  void _skipTo(int index) {
    if (index < 0) return;
    if (playing || paused) {
      unawaited(playIndex(index));
    } else {
      playlist.setCurrent(index);
      unawaited(equalizer.applyForCurrent());
    }
  }

  @override
  void toggleShuffle() {
    shuffle = !shuffle;
    notifyListeners();
  }

  @override
  void toggleRepeat() {
    repeat = !repeat;
    notifyListeners();
  }

  /// The Playlist Editor's `Repeat` as gen_ff's core keeps it: 0 off, 1
  /// the playlist, -1 the track (repeat with manual playlist advance;
  /// Core::getRepeat).
  int get repeatValue => !repeat
      ? 0
      : manualAdvance
      ? -1
      : 1;

  /// Sets [repeatValue]: 0 turns repeat and manual advance off, a positive
  /// value repeats the playlist and a negative one the track
  /// (Core::setRepeat).
  set repeatValue(int value) {
    final repeat = value != 0;
    final manualAdvance = value < 0;
    if (repeat == this.repeat && manualAdvance == this.manualAdvance) return;
    this.repeat = repeat;
    this.manualAdvance = manualAdvance;
    notifyListeners();
  }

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
  void setSeek(int value) {
    position = value.clamp(0, 256);
    final total = playlist.currentEntry?.duration;
    if (total != null) {
      _seekEngines(total * (position / 256));
    }
    notifyListeners();
  }

  /// Seeks to exactly [target] in the [total] long track: the position
  /// bar's 256 steps are minutes apart on a long audiobook.
  void _seek(Duration target, Duration total) {
    position = (target.inMilliseconds * 256 ~/ total.inMilliseconds).clamp(
      0,
      256,
    );
    _seekEngines(target);
    notifyListeners();
  }

  void _seekEngines(Duration target) {
    _outputs.seek(target);
    elapsedSec = target.inSeconds;
  }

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

  /// Follows the playback position for the display and seek bar.
  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_requests.isLoading) return;
      final elapsed = _outputs.position;
      final total = playlist.currentEntry?.duration;
      if (playing &&
          total != null &&
          total > Duration.zero &&
          elapsed >= total + overrunGrace) {
        _onTrackFinished(_requests.current);
        return;
      }
      if (playing &&
          total != null &&
          total > Duration.zero &&
          !_outputs.onVideo &&
          !casting &&
          _maybeCrossfade(elapsed, total)) {
        return;
      }
      if (playing &&
          total != null &&
          total > Duration.zero &&
          ProgressTracker.playedEnough(elapsed, total)) {
        _progress.countPlay();
      }
      if (playing && _progress.due(elapsed)) {
        _progress.report(at: elapsed);
      }
      final seconds = elapsed.inSeconds;
      final pos = total == null || total.inMilliseconds == 0
          ? 0
          : (elapsed.inMilliseconds * 256 ~/ total.inMilliseconds).clamp(
              0,
              256,
            );
      if (seconds == elapsedSec && pos == position) return;
      elapsedSec = seconds;
      position = pos;
      notifyListeners();
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  @override
  void dispose() {
    if (playing || paused) _reportPlace();
    _stopTicker();
    _volume.dispose();
    _outputs.dispose();
    engine.streamInfo.removeListener(_streamInfoChanged);
    engine.loading.removeListener(_engineLoadingChanged);
    unawaited(engine.stop());
    engine.dispose();
    video?.dispose();
    equalizer.dispose();
    options.dispose();
    layout.dispose();
    playlist.removeListener(notifyListeners);
    playlist.dispose();
    buffering.removeListener(_bufferingChanged);
    buffering.dispose();
    stopRequests.dispose();
    streamLoading.dispose();
    super.dispose();
  }
}
