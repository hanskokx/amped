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
import "crossfade_rule.dart";
import "eq_presets.dart";
import "equalizer_control.dart";
import "loading_notice.dart";
import "opened_track.dart";
import "play_order.dart";
import "play_requests.dart";
import "playback_clock.dart";
import "playback_options.dart";
import "playback_outputs.dart";
import "progress_tracker.dart";
import "subtitle_loader.dart";
import "track_opener.dart";
import "track_titles.dart";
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
    _subtitles = SubtitleLoader(remoteFiles: files);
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
  late final SubtitleLoader _subtitles;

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
      _clock.elapsedSec = at.inSeconds;
      _progress.report(at: seekTo);
    }
    // Paused at the device, or dropped by it: the buttons say so too.
    if (wasPaused && playing) {
      playing = false;
      paused = true;
      playIcon = 1;
      _clock.stop();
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
  int playIcon = 2;

  @override
  int get preamp => equalizer.preamp;

  @override
  List<int> get eqBands => equalizer.bands;

  @override
  bool get eqEnabled => equalizer.enabled;

  @override
  bool get eqAuto => equalizer.auto;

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
      _clock.start(_tick);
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
    if (playing || paused) _progress.report();
    final request = _requests.begin();
    _opener.checkingLogin.value = false;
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
    _opening = (entry: entry, index: index);
    final opened =
        (await _opener.open(
          entry,
          isWanted: () => _requests.isCurrent(request),
        )).fold(
          onSuccess: (track) => track,
          onError: (failure, _) {
            _notOpened(entry, request, failure);
            return null;
          },
        );
    if (opened == null || !_requests.isCurrent(request)) return;
    final place = _opening!.index;
    final video = this.video;
    var location = opened.location;
    final soundOnly = opened.route == TrackRoute.videoSoundOnly;
    // Such a route is given only with a video engine.
    if (video != null && (soundOnly || opened.route == TrackRoute.video)) {
      // Its sound does not go through SoLoud, so there is nothing to fade.
      await engine.stop();
      if (!_requests.isCurrent(request)) return;
      videoSoundOnly.value = soundOnly;
      final length = await video.play(
        opened.videoLocation,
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
      if (videoAutoOpen && !soundOnly) setVideoOpen(true);
      if (!soundOnly) {
        unawaited(
          _addSubtitleFiles(
            opened.share ?? entry.location,
            video,
            request,
            ask: opened.share == null,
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
    if (opened.route == TrackRoute.decodedAudio) {
      final sound = await video?.extractAudio(location);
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

  /// The entry that [playIndex] last had opened, and where it was in the
  /// playlist then, or when its login had been asked for.
  ({PlaylistEntry entry, int index})? _opening;

  /// Has the user asked for a login the entry being opened needs. One that is
  /// given once another entry has been made current counts as declined: that
  /// one is not played over.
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
    if (!isWanted()) return answer;
    final entry = _opening!.entry;
    _opening = (entry: entry, index: _placeOf(entry));
    if (answer != ShareSignIn.signedIn ||
        identical(playlist.currentEntry, entry)) {
      return answer;
    }
    Arcane.log(
      "A login was given, but another entry is current by now",
      level: Level.debug,
      module: "PlayerState",
      method: "_signIn",
    );
    return ShareSignIn.cancelled;
  }

  /// Moves on from [entry], which was not opened for [request], or stops.
  void _notOpened(PlaylistEntry entry, int request, TrackOpenFailure failure) {
    if (!_requests.isCurrent(request)) return;
    switch (failure) {
      case TrackSuperseded():
        return;
      // The next entry may want the same login, so neither a Cancel nor a
      // question put off moves on to it.
      case TrackSignInDeclined():
        _halt();
      case TrackCannotOpen():
        _requests.loaded(request);
        final index = _placeOf(entry);
        // Another entry was made current without playing it: that one stays.
        if (index >= 0 && index != playlist.current) {
          stop();
        } else {
          _skipUnplayable(index);
        }
    }
  }

  /// Where [entry] is in the playlist now, or -1 when it was taken out.
  int _placeOf(PlaylistEntry entry) =>
      playlist.entries.indexWhere((e) => identical(e, entry));

  /// Shows the playback as already [resumeAt] into the [length] long track.
  void _resumedAt(Duration resumeAt, Duration length) {
    _progress.resumedAt(resumeAt);
    // While casting, the ticker follows the device's position, and the app
    // sends the track there from where the player is.
    if (casting) cast!.seek(resumeAt);
    _clock.resumedAt(resumeAt, length);
    notifyListeners();
  }

  /// Shows [entry] as playing, [length] long.
  void _startedPlaying(PlaylistEntry entry, Duration length) {
    _progress.trackStarted(entry);
    _fellBackTo = null;
    playlist.updateEntry(entry, duration: length);
    // Pick up tags changed since the file was cached.
    unawaited(playlist.refreshTags(entry));
    playing = true;
    paused = false;
    playIcon = 0;
    _clock.reset();
    _clock.start(_tick);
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

  /// The request whose track already crossfaded, or was found not to, so
  /// the ticker decides only once per track.
  int _crossfadeChecked = -1;

  /// Starts the next track fading in under the end of the current one, when
  /// crossfading is on, the track is long enough, and playback goes on
  /// after it; [elapsed] and [total] are the current track's.
  bool _maybeCrossfade(Duration elapsed, Duration total) {
    final request = _requests.current;
    if (!crossfade || _crossfadeChecked == request) return false;
    if (!CrossfadeRule.isDue(elapsed: elapsed, total: total)) return false;
    _crossfadeChecked = request;
    if (_order.stopAfterCurrent) return false;
    final next = _order.afterTrack();
    if (next < 0) return false;
    if (!CrossfadeRule.canFadeInto(playlist.entryAt(next).location)) {
      return false;
    }
    Arcane.log(
      "Crossfading into the next track",
      level: Level.debug,
      module: "PlayerState",
      method: "_maybeCrossfade",
      metadata: {"index": "$next"},
    );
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
  /// counts as finished ([PlaybackClock.overrunGrace]).
  static const Duration overrunGrace = PlaybackClock.overrunGrace;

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
    if (_order.stopAfterCurrent) {
      _order.stopAfterCurrent = false;
      stop();
      return;
    }
    final next = _order.afterTrack();
    if (next < 0) {
      stop();
    } else {
      unawaited(playIndex(next));
    }
  }

  /// Adds the subtitle files beside the video at [location], on this machine
  /// or on a share, as tracks to choose from.
  Future<void> _addSubtitleFiles(
    String location,
    VideoEngine video,
    int request, {
    required bool ask,
  }) async {
    final added = await _subtitles.add(
      location,
      video,
      ask: ask,
      isWanted: () => _requests.isCurrent(request),
    );
    added.fold(
      onSuccess: (_) {},
      onError: (_, _) => Arcane.log(
        "The video plays without the subtitle files beside it",
        level: Level.debug,
        module: "PlayerState",
        method: "_addSubtitleFiles",
      ),
    );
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
      _progress.report();
      _clock.stop();
    } else {
      _clock.start(_tick);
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
    if (playing || paused) _progress.report();
    _requests.supersede();
    _opener.giveUp();
    _fellBackTo = null;
    _castFollow = false;
    unawaited(cast?.stop(silent: true));
    unawaited(engine.stop());
    _closeVideo();
    playing = false;
    paused = false;
    _clock.reset();
    playIcon = 2;
    _clock.stop();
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
  void seekBy(Duration delta) =>
      _clock.seekBy(delta, isActive: playing || paused);

  /// Seeks the playing track to [at] (as far as its length allows).
  void seekTo(Duration at) => _clock.seekTo(at);

  /// Up/Down arrows (`VOLUMEUP`/`DOWN`): about 2% per press.
  void volumeBy(int delta) => _volume.by(delta);

  /// Ctrl+Z / Ctrl+B (`BUTTON1_CTRL` / `BUTTON5_CTRL`): the
  /// first or last track.
  void firstTrack() => _skipTo(playlist.isEmpty ? -1 : 0);

  void lastTrack() => _skipTo(playlist.length - 1);

  /// Numpad 1/3 (`JUMP10BACK`/`FWD`): ten tracks back or forward.
  void jumpTracks(int delta) => _skipTo(_order.jump(delta));

  /// Next/previous track: plays it when something was playing, otherwise
  /// just makes it current.
  @override
  void next() => _skipTo(_order.next());

  @override
  void prev() => _skipTo(_order.previous());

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

  /// Follows the playback position: moves on from a track that has ended or is
  /// about to, counts it, reports its place, and shows it.
  void _tick() {
    if (_requests.isLoading) return;
    final elapsed = _outputs.position;
    final total = playlist.currentEntry?.duration;
    if (playing && total != null && total > Duration.zero) {
      if (PlaybackClock.hasOverrun(elapsed, total)) {
        Arcane.log(
          "The track ran past its length; taking it as finished",
          level: Level.debug,
          module: "PlayerState",
          method: "_tick",
        );
        _onTrackFinished(_requests.current);
        return;
      }
      if (!_outputs.onVideo && !casting && _maybeCrossfade(elapsed, total)) {
        return;
      }
      if (ProgressTracker.playedEnough(elapsed, total)) _progress.countPlay();
    }
    if (playing && _progress.due(elapsed)) _progress.report(at: elapsed);
    _clock.show(elapsed);
  }

  @override
  void dispose() {
    if (playing || paused) _progress.report();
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
    stopRequests.dispose();
    super.dispose();
  }
}
