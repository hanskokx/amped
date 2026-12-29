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
import "equalizer.dart";
import "subtitle_files.dart";
import "video_engine.dart";

const String _kWindowShadeKey = "amped.window_shade";
const String _kAlwaysOnTopKey = "amped.always_on_top";
const String _kVideoAlwaysOnTopKey = "amped.video_always_on_top";
const String _kEqOpenKey = "amped.eq_open";
const String _kEqShadeKey = "amped.eq_shade";
const String _kPlOpenKey = "amped.pl_open";
const String _kMainOpenKey = "amped.main_open";
const String _kPlShadeKey = "amped.pl_shade";
const String _kVideoOpenKey = "amped.video_open";
const String _kVideoAutoOpenKey = "amped.video_autoopen";
const String _kVideoAutoCloseKey = "amped.video_autoclose";
const String _kVideoStopCloseKey = "amped.video_stopclose";
const String _kVideoAutoResumeKey = "amped.video_auto_resume";
const String _kLibraryOpenKey = "amped.library_open";
const String _kAlbumArtOpenKey = "amped.albumart_open";
const String _kTimeRemainingKey = "amped.time_remaining";
const String _kUiScaleKey = "amped.ui_scale";
const String _kActiveSkinKey = "amped.active_skin";
const String _kEqPreampKey = "amped.eq_preamp";
const String _kEqBandsKey = "amped.eq_bands";
const String _kEqEnabledKey = "amped.eq_enabled";
const String _kEqAutoKey = "amped.eq_auto";
const String _kClassicVisKey = "amped.classic_vis";
const String _kCrossfadeKey = "amped.crossfade";
const String _kAutoResumeKey = "amped.auto_resume";

/// [d] as `m:ss`, or `h:mm:ss` from an hour up.
@visibleForTesting
String formatTrackLength(Duration d) {
  final s = d.inSeconds;
  final ss = (s % 60).toString().padLeft(2, "0");
  if (s < 3600) return "${s ~/ 60}:$ss";
  return "${s ~/ 3600}:${(s ~/ 60 % 60).toString().padLeft(2, "0")}:$ss";
}

/// The `amped.window_<name>_w/h` preference keys for a window size.
String _windowSizeKey(String window, String axis) =>
    "amped.window_${window}_$axis";

/// The `amped.window_<name>_x/y` preference keys for a window position.
String _windowPosKey(String window, String axis) =>
    "amped.window_${window}_$axis";

/// Playback and UI state for the player, mirroring the flags tracked by the
/// original main window. Playback goes through [AudioEngine]; the
/// tracks come from [playlist].
class PlayerState extends ArcaneService
    implements ClassicPlayer, VideoSettings, PlaybackSettings {
  PlayerState({
    required KeyValueStore store,
    this.windowShade = false,
    this.alwaysOnTop = false,
    this.eqOpen = false,
    this.eqShade = false,
    this.mainOpen = true,
    this.plOpen = false,
    this.plShade = false,
    this.videoOpen = false,
    this.libraryOpen = false,
    this.albumArtOpen = false,
    this.timeRemaining = false,
    double uiScale = 1.0,
    AudioEngine? engine,
    this.video,
    Playlist? playlist,
    RemoteFiles? remoteFiles,
  }) : _store = store,
       eqPresets = EqPresets(store),
       playlist = playlist ?? Playlist(),
       _remoteFiles = remoteFiles ?? RemoteFiles.shared,
       _uiScale = uiScale.clamp(1.0, 2.0),
       _engine = engine ?? AudioEngine() {
    this.playlist.addListener(notifyListeners);
    _engine.streamInfo.addListener(_streamInfoChanged);
    _engine.loading.addListener(_engineLoadingChanged);
    buffering.addListener(_bufferingChanged);
  }

  /// Where the player's settings are saved.
  final KeyValueStore _store;

  /// The Equalizer presets, saved in the same store.
  final EqPresets eqPresets;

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
  final ValueNotifier<bool> videoSoundOnly = ValueNotifier(false);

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
        (_engine.loading.value || _checkingLogin) &&
        !casting &&
        !_engine.crossfading &&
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
    final info = _engine.streamInfo.value;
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

  final AudioEngine _engine;

  /// The audio engine (exposed so the app can start the device early).
  AudioEngine get engine => _engine;

  /// Draws video files' pictures; null when video is not available, and
  /// video files then do not play.
  final VideoEngine? video;

  /// The device the video plays on, when it is sent to one (Chromecast).
  /// While it [VideoCast.active], the video here is paused and the
  /// controls act on the device.
  VideoCast? get cast => _cast;
  set cast(VideoCast? value) {
    _cast?.removeListener(_followCastVolume);
    _cast = value;
    value?.addListener(_followCastVolume);
    _followCastVolume();
  }

  VideoCast? _cast;

  /// The volume from before a cast, while [volume] is the device's.
  int? _volumeBeforeCast;

  /// While casting, [volume] is the device's level; the volume from before
  /// comes back when the cast ends.
  void _followCastVolume() {
    final cast = _cast;
    if (cast != null && cast.active) {
      final level = cast.volume;
      if (level == null) return;
      _volumeBeforeCast ??= volume;
      _applyVolume((level * 255).round());
    } else if (cast == null || !(cast.connecting || cast.switching)) {
      final before = _volumeBeforeCast;
      if (before == null) return;
      _volumeBeforeCast = null;
      _applyVolume(before);
    }
  }

  /// Takes [value] here and as the system volume, sending the device nothing.
  void _applyVolume(int value) {
    if (value == volume) return;
    volume = value;
    _engine.setVolume(_localGain);
    video?.setVolume(_localGain);
    onVolumeSet?.call(volume / 255);
    notifyListeners();
  }

  /// Sends the track that started to the device the last one played on.
  VoidCallback? castFollow;

  /// Whether the next track to start goes to the device the last one did.
  bool _castFollow = false;

  /// The device ended the track by itself.
  void castFinished() => _onTrackFinished(_playRequest);

  /// Whether the video plays on a device, or is moving between two.
  bool get casting => (cast?.active ?? false) || (cast?.switching ?? false);

  /// Pauses the playback here, as the track went to a device.
  void castStarted() {
    _engine.setPaused(true);
    video?.setPaused(true);
    notifyListeners();
  }

  /// Brings the track back here, at [at] and paused as the device had it.
  void castEnded(Duration at, bool wasPaused) {
    if (!(playing || paused)) return;
    final video = this.video;
    _engine.setVolume(_localGain);
    video?.setVolume(_localGain);
    // A station has no position to go back to.
    final length = playlist.currentEntry?.duration ?? Duration.zero;
    final seekTo = length > Duration.zero ? at : null;
    if (video != null && video.active) {
      if (seekTo != null) video.seek(seekTo);
      video.setPaused(wasPaused);
    } else {
      if (seekTo != null) _engine.seek(seekTo);
      _engine.setPaused(wasPaused);
    }
    if (seekTo != null) {
      elapsedSec = at.inSeconds;
      _reportProgress(position: seekTo);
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

  /// Whether a video continues where it was left off without asking
  /// (`video_auto_resume`).
  @override
  bool videoAutoResume = true;

  /// Whether the Video window opens when a video starts
  /// (`config_video_autoopen`).
  @override
  bool videoAutoOpen = true;

  /// Whether the Video window closes when the video stops
  /// (`config_video_autoclose`).
  @override
  bool videoAutoClose = true;

  /// Whether closing the Video window stops a playing video
  /// (`config_video_stopclose`); the sound plays on otherwise.
  @override
  bool videoStopOnClose = true;

  @override
  void setVideoAutoResume(bool value) {
    if (videoAutoResume == value) return;
    videoAutoResume = value;
    unawaited(_saveBool(_kVideoAutoResumeKey, value));
    notifyListeners();
  }

  @override
  void setVideoAutoOpen(bool value) {
    if (videoAutoOpen == value) return;
    videoAutoOpen = value;
    unawaited(_saveBool(_kVideoAutoOpenKey, value));
    notifyListeners();
  }

  @override
  void setVideoAutoClose(bool value) {
    if (videoAutoClose == value) return;
    videoAutoClose = value;
    unawaited(_saveBool(_kVideoAutoCloseKey, value));
    notifyListeners();
  }

  @override
  void setVideoStopOnClose(bool value) {
    if (videoStopOnClose == value) return;
    videoStopOnClose = value;
    unawaited(_saveBool(_kVideoStopCloseKey, value));
    notifyListeners();
  }

  /// Restores the saved Video options.
  Future<void> loadVideoOptions() async {
    videoAutoResume = _store.getBool(_kVideoAutoResumeKey) ?? true;
    videoAutoOpen = _store.getBool(_kVideoAutoOpenKey) ?? true;
    videoAutoClose = _store.getBool(_kVideoAutoCloseKey) ?? true;
    videoStopOnClose = _store.getBool(_kVideoStopCloseKey) ?? true;
    videoAlwaysOnTop = _store.getBool(_kVideoAlwaysOnTopKey) ?? false;
    notifyListeners();
  }

  /// Whether the playing track is a video (`video_isVideoPlaying`).
  bool get videoPlaying => video?.active ?? false;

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
  void startVisualization() => _engine.startVisualization();

  @override
  void stopVisualization() => _engine.stopVisualization();

  @override
  (Float32List, Float32List)? get visualizationSamples =>
      _engine.visualizationSamples;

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
  bool eqOpen = false;
  @override
  bool eqShade = false;

  /// Whether the main window is shown (`config_mw_open`; Alt+W).
  bool mainOpen = true;

  @override
  bool plOpen = false;
  @override
  bool plShade = false;
  @override
  bool windowShade = false;
  @override
  bool alwaysOnTop = false;
  bool videoOpen = false;
  bool libraryOpen = false;

  /// Whether the Album Art window is open (gen_classicart `wnd_open`).
  bool albumArtOpen = false;

  /// Whether the time display counts down (`config_timeleftmode`).
  @override
  bool timeRemaining = false;
  bool active = true;

  double _uiScale = 1.0;

  /// The window scaling factor (1.0, 2.0, or 3.0) from the Window menu.
  @override
  double get uiScale => _uiScale;

  /// 0..255, volume.bmp row index maps `volume * 27 / 255`.
  @override
  int volume = 200;

  /// Whether [volume] mirrors the device's own volume, as on a phone. The
  /// sound is then left at full here: the system applies the level, and
  /// scaling it again would make the slider quieter than the buttons.
  bool followsSystemVolume = false;

  double get _localGain => followsSystemVolume ? 1 : volume / 255;

  /// Takes a level (0..1) the system volume changed to, without sending it
  /// back to the system.
  void systemVolumeChanged(double level) {
    final value = (level.clamp(0.0, 1.0) * 255).round();
    if (value == volume) return;
    if (casting) _volumeBeforeCast ??= volume;
    volume = value;
    cast?.setVolume(volume / 255);
    notifyListeners();
  }

  /// Called with the new level (0..1) when the slider moves, to pass it on
  /// to the system volume.
  void Function(double level)? onVolumeSet;

  /// The playback speeds the slider snaps to.
  static const List<double> speeds = [0.5, 1, 1.2, 1.5, 1.7, 2, 3];

  /// The playback rate, one of [speeds]; 1 is normal.
  @override
  double playbackSpeed = 1;

  @override
  List<double> get playbackSpeeds => speeds;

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

  /// The preamp slider: 0 (top, +12 dB) to 63 (bottom, -12 dB), 31 = 0 dB,
  /// as the original's `config_preamp`.
  @override
  int preamp = Equalizer.neutral;

  /// The 10 band sliders (70 Hz to 16 kHz), in the preamp's scale
  /// (`eq_tab`).
  @override
  final List<int> eqBands = List.filled(10, Equalizer.neutral);

  /// Whether the Equalizer is enabled (the ON button; off at first, as
  /// `config_use_eq`).
  @override
  bool eqEnabled = false;

  /// Whether the Equalizer presets auto-load per song (the AUTO button).
  @override
  bool eqAuto = false;

  Timer? _ticker;

  /// Bumped on every new playback request, so a slow track load that has been
  /// superseded does not start playing.
  int _playRequest = 0;

  /// The request whose track is being loaded, so the ticker does not judge
  /// the previous track's position against the new track's length.
  int _startingRequest = -1;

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

  /// Told where the user is in a track of a remote source (a podcast
  /// episode), now and then while it plays and when it stops, pauses, is
  /// skipped or ends. Set by the app, which keeps and sends it on.
  void Function(
    PlaylistEntry entry,
    Duration position,
    Duration length, {
    required bool finished,
  })?
  progressReporter;

  /// Told when the current track has been played enough to count as a play:
  /// half of it, or [playCountCap] of it, or all of it. Set by the app,
  /// which keeps the play counts. Never told twice for one start of a track.
  void Function(PlaylistEntry entry)? playCounter;

  /// The offline downloads, to fall back to a downloaded copy when a
  /// streamed track fails to play. Set by the app once the downloads exist;
  /// null until then, and then nothing falls back.
  DownloadService? downloads;

  /// The most that is played of a track before it counts as played.
  static const Duration playCountCap = Duration(minutes: 4);

  /// The play request that was already counted.
  int _countedRequest = -1;

  /// Counts the current track as played, once per start. Streams (no known
  /// length) are not counted.
  void _countPlay() {
    if (_countedRequest == _playRequest) return;
    final entry = playlist.currentEntry;
    final length = entry?.duration;
    if (entry == null || length == null || length <= Duration.zero) return;
    _countedRequest = _playRequest;
    playCounter?.call(entry);
  }

  /// Whether [elapsed] of a [total] long track is enough to count it.
  static bool playedEnough(Duration elapsed, Duration total) {
    final threshold = total ~/ 2;
    return elapsed >= (threshold < playCountCap ? threshold : playCountCap);
  }

  /// How far playback was when progress was last reported, and whether the
  /// current track already ended (nothing is reported after that).
  Duration _lastReported = Duration.zero;
  bool _ended = false;

  /// Whether the local file at a location keeps its place, as a source's
  /// track does: an audiobook or a podcast episode of a local folder.
  bool Function(String location)? keepsPlace;

  bool _keepsPlace(PlaylistEntry entry) =>
      entry.isSource || (keepsPlace?.call(entry.location) ?? false);

  /// Reports the current track's progress when it keeps its place:
  /// [position] (the engine's by default), or the whole track when
  /// [finished].
  void _reportProgress({Duration? position, bool finished = false}) {
    final entry = playlist.currentEntry;
    final length = entry?.duration;
    final report = progressReporter;
    if (entry == null ||
        report == null ||
        !_keepsPlace(entry) ||
        length == null ||
        length <= Duration.zero ||
        // A track is being loaded: the position is the previous one's.
        _startingRequest == _playRequest ||
        (_ended && !finished)) {
      return;
    }
    // While casting, the device's clock is the one that runs.
    final at = finished
        ? length
        : (position ?? (casting ? cast!.position : _engine.position));
    _lastReported = at;
    if (finished) _ended = true;
    report(entry, at, length, finished: finished);
  }

  /// How often the progress is reported while a track plays.
  static const Duration progressInterval = Duration(seconds: 15);

  /// The Play button: resumes when paused, restarts the current track when
  /// playing, otherwise starts the current (or first) track. In shuffle mode
  /// with no track picked or selected yet, it starts a random track.
  @override
  void togglePlay() {
    if (paused) {
      paused = false;
      playing = true;
      playIcon = 0;
      _engine.setPaused(casting);
      video?.setPaused(casting);
      cast?.setPaused(false);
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
    if (playing || paused) _reportProgress();
    final request = ++_playRequest;
    _setCheckingLogin(checking: false);
    _startingRequest = request;
    // A cast goes on with this track.
    if (casting || (cast?.connecting ?? false)) {
      _castFollow = true;
      cast!.hold();
    }
    playlist.setCurrent(index);
    final entry = playlist.currentEntry!;
    // A source track's tags are in the cache; the notification wants them.
    if (entry.isSource) await playlist.tagsRead(entry);
    if (request != _playRequest) return;
    _startingAt = startNext?.location == entry.location ? startNext : null;
    final resumeAt =
        _startingAt?.at ??
        (_keepsPlace(entry) ? await resumeOffer?.call(entry) : null);
    if (request != _playRequest) return;
    // AUTO loads the track's preset before it starts.
    if (eqAuto) {
      final preset = await _autoPreset(entry);
      if (request != _playRequest) return;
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
          if (request != _playRequest) return;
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
          if (request != _playRequest) return;
          // The copy's size tells whether it is long.
          if (!streamed) {
            longAudio = video != null && Playlist.playsInVideoEngine(location);
          }
        }
        break;
      } on Object catch (error) {
        if (request != _playRequest) return;
        buffering.value = null;
        // Asked once for each time it is played.
        final answer = entry.isSource && !signedIn
            ? await _signIn(entry, request, error)
            : ShareSignIn.unavailable;
        if (request != _playRequest) return;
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
      if (request != _playRequest) return;
    }
    if (isVideo || soundInVideoEngine) {
      if (video == null) {
        if (_startingRequest == request) _startingRequest = -1;
        _skipUnplayable(place);
        return;
      }
      // Its sound does not go through SoLoud, so there is nothing to fade.
      await _engine.stop();
      if (request != _playRequest) return;
      videoSoundOnly.value = soundInVideoEngine;
      final length = await video.play(
        videoLocation,
        volume: _castFollow ? 0 : _localGain,
        speed: playbackSpeed,
        onFinished: () => _onTrackFinished(request),
      );
      if (_startingRequest == request) _startingRequest = -1;
      if (request != _playRequest) return;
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
      if (request != _playRequest) return;
      if (sound == null) {
        if (_startingRequest == request) _startingRequest = -1;
        _skipUnplayable(place);
        return;
      }
      location = sound;
    }
    final length = await _engine.play(
      location,
      volume: _castFollow ? 0 : _localGain,
      speed: playbackSpeed,
      onFinished: () => _onTrackFinished(request),
      crossfade: crossfade,
    );
    if (_startingRequest == request) _startingRequest = -1;
    if (request != _playRequest) return;
    if (length == null) {
      _skipUnplayable(place);
      return;
    }
    _closeVideo();
    _startedPlaying(entry, length);
    if (resumeAt != null && resumeAt < length) {
      _engine.seek(resumeAt);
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
        if (request != _playRequest) return;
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
    if (request == _playRequest) {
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
            isWanted: () => request == _playRequest,
            onChecking: ({required checking}) {
              if (request == _playRequest) {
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
      if (request == _playRequest) _setCheckingLogin(checking: false);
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
    if (request != _playRequest) return;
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
    if (_startingRequest == request) _startingRequest = -1;
    // Another entry was made current without playing it: that one stays.
    if (index >= 0 && index != playlist.current) {
      stop();
      return;
    }
    _skipUnplayable(index);
  }

  /// Shows the playback as already [resumeAt] into the [length] long track.
  void _resumedAt(Duration resumeAt, Duration length) {
    _lastReported = resumeAt;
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
    _ended = false;
    _fellBackTo = null;
    _lastReported = Duration.zero;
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
      _engine.setPaused(true);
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
      final request = _playRequest;
      unawaited(
        handler(playlist.entryAt(index), index).then((handled) {
          // Another track was chosen while it asked.
          if (request != _playRequest) return;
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

  /// The preset AUTO picks for [entry] ([eqPresets.forTrack]), waiting for
  /// its tags when its genre is needed; `null` for streams, which have none.
  /// A source's track (a phone's music library, a server's) has tags, so
  /// its genre picks a preset as a file's does.
  Future<EqPreset?> _autoPreset(PlaylistEntry entry) async {
    if (!entry.hasTags) return null;
    return eqPresets.forTrack(
      entry.location,
      genres: () async {
        await playlist.tagsRead(entry);
        return entry.genres;
      },
    );
  }

  /// Applies AUTO's preset for the current entry, when AUTO is still on
  /// and the entry still current once it is known.
  Future<void> _autoLoadCurrent() async {
    final entry = playlist.currentEntry;
    if (!eqAuto || entry == null) return;
    final preset = await _autoPreset(entry);
    if (preset == null || !eqAuto) return;
    if (!identical(playlist.currentEntry, entry)) return;
    applyEq(preset.preamp, preset.bands);
  }

  /// Whether playback stops when the current track ends (Ctrl+V,
  /// `BUTTON4_CTRL`).
  bool stopAfterCurrent = false;

  void toggleStopAfterCurrent() {
    stopAfterCurrent = !stopAfterCurrent;
    notifyListeners();
  }

  /// Whether a podcast episode or audiobook continues where it was left off
  /// without asking. When off, the app asks first.
  @override
  bool autoResume = true;

  @override
  void setAutoResume(bool value) {
    if (autoResume == value) return;
    autoResume = value;
    unawaited(_saveBool(_kAutoResumeKey, value));
    notifyListeners();
  }

  /// Restores the saved automatic resuming setting; on unless turned off.
  Future<void> loadAutoResume() async {
    autoResume = _store.getBool(_kAutoResumeKey) ?? true;
    notifyListeners();
  }

  /// Whether a track fades into the next as it ends (`Enable crossfading`
  /// in the Audio options, which modern skins bind toggles to).
  @override
  bool crossfade = false;

  /// How long the end of one track and the start of the next overlap when
  /// crossfading.
  static const Duration crossfadeLength = Duration(seconds: 5);

  /// The request whose track already crossfaded, or was found not to, so
  /// the ticker decides only once per track.
  int _crossfadeChecked = -1;

  @override
  void setCrossfade(bool value) {
    if (crossfade == value) return;
    crossfade = value;
    unawaited(_saveBool(_kCrossfadeKey, value));
    notifyListeners();
  }

  /// Restores the saved crossfading setting.
  Future<void> loadCrossfade() async {
    crossfade = _loadBool(_store, _kCrossfadeKey);
    notifyListeners();
  }

  /// Starts the next track fading in under the end of the current one, when
  /// crossfading is on, the track is long enough, and playback goes on
  /// after it; [elapsed] and [total] are the current track's.
  bool _maybeCrossfade(Duration elapsed, Duration total) {
    final request = _playRequest;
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
    if (request != _playRequest) return;
    _countPlay();
    _reportProgress(finished: true);
    // Anything that follows (the next track, or a stop) supersedes this
    // request, so a second end report for the same track is ignored.
    _playRequest++;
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
        if (request != _playRequest) return;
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
      if (request != _playRequest) return;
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
    _engine.setPaused(paused || casting);
    video?.setPaused(paused || casting);
    cast?.setPaused(paused);
    if (paused) {
      _reportProgress();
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
    if (playing || paused) _reportProgress();
    _playRequest++;
    _setCheckingLogin(checking: false);
    _fellBackTo = null;
    buffering.value = null;
    _castFollow = false;
    unawaited(cast?.stop(silent: true));
    unawaited(_engine.stop());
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
    final request = _playRequest;
    const steps = 20;
    for (var i = steps - 1; i >= 0; i--) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (request != _playRequest) return;
      _engine.setVolume(_localGain * i / steps);
      video?.setVolume(_localGain * i / steps);
    }
    stop();
    _engine.setVolume(_localGain);
    video?.setVolume(_localGain);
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
  void volumeBy(int delta) => setVolume(volume + delta);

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
      unawaited(_autoLoadCurrent());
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
  void setVolume(int value) {
    if (casting) _volumeBeforeCast ??= volume;
    volume = value.clamp(0, 255);
    _engine.setVolume(_localGain);
    video?.setVolume(_localGain);
    cast?.setVolume(volume / 255);
    onVolumeSet?.call(volume / 255);
    notifyListeners();
  }

  /// The volume before muting.
  int _volumeBeforeMute = 200;

  /// Whether the volume is all the way down.
  bool get muted => volume == 0;

  /// Mutes, or brings back the volume from before.
  void toggleMute() {
    if (volume > 0) {
      _volumeBeforeMute = volume;
      setVolume(0);
    } else {
      setVolume(_volumeBeforeMute);
    }
  }

  /// Plays at the entry of [speeds] closest to [value].
  @override
  void setPlaybackSpeed(double value) {
    playbackSpeed = speeds.reduce(
      (a, b) => (a - value).abs() <= (b - value).abs() ? a : b,
    );
    _engine.setSpeed(playbackSpeed);
    video?.setSpeed(playbackSpeed);
    notifyListeners();
  }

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
    _engine.seek(target);
    video?.seek(target);
    cast?.seek(target);
    elapsedSec = target.inSeconds;
  }

  @override
  void setPreamp(int value) {
    final clamped = value.clamp(0, 63);
    if (clamped == preamp) return;
    preamp = clamped;
    _eqChanged();
  }

  @override
  void setEqBand(int index, int value) {
    if (index < 0 || index >= eqBands.length) return;
    final clamped = value.clamp(0, 63);
    if (clamped == eqBands[index]) return;
    eqBands[index] = clamped;
    _eqChanged();
  }

  @override
  void setEqEnabled(bool value) {
    if (eqEnabled == value) return;
    eqEnabled = value;
    _eqChanged();
  }

  @override
  void setEqAuto(bool value) {
    if (eqAuto == value) return;
    eqAuto = value;
    _eqChanged();
    // Switching AUTO on loads the current track's preset right away.
    if (value) unawaited(_autoLoadCurrent());
  }

  /// The main window's classic visualization options.
  @override
  ClassicVisOptions classicVis = const ClassicVisOptions();

  void setClassicVis(ClassicVisOptions options) {
    classicVis = options;
    unawaited(_saveClassicVis());
    notifyListeners();
  }

  /// A click on the visualization: spectrum, oscilloscope, off, ...
  @override
  void cycleClassicVis() {
    const modes = ClassicVisMode.values;
    setClassicVis(
      classicVis.copyWith(
        mode: modes[(classicVis.mode.index + 1) % modes.length],
      ),
    );
  }

  Future<void> _saveClassicVis() async {
    final o = classicVis;
    await _store.setStringList(_kClassicVisKey, [
      "${o.mode.index}",
      "${o.analyzerStyle.index}",
      "${o.thinBands ? 1 : 0}",
      "${o.scopeStyle.index}",
      "${o.peaks ? 1 : 0}",
      "${o.falloff}",
      "${o.peakFalloff}",
      "${o.refresh}",
    ]);
  }

  /// Restores the saved classic visualization options.
  Future<void> loadClassicVis() async {
    final saved = _store.getStringList(_kClassicVisKey);
    if (saved == null || saved.length < 8) return;
    int at(int i, int max) => (int.tryParse(saved[i]) ?? 0).clamp(0, max);
    classicVis = ClassicVisOptions(
      mode: ClassicVisMode.values[at(0, 2)],
      analyzerStyle: AnalyzerStyle.values[at(1, 2)],
      thinBands: at(2, 1) == 1,
      scopeStyle: ScopeStyle.values[at(3, 2)],
      peaks: at(4, 1) == 1,
      falloff: at(5, 4),
      peakFalloff: at(6, 4),
      refresh: at(7, 4).clamp(1, 4),
    );
  }

  /// Sends the EQ settings to the audio engine (`eq_set`), saves them, and
  /// notifies listeners.
  void _eqChanged() {
    _engine.setEqualizer(enabled: eqEnabled, preamp: preamp, bands: eqBands);
    unawaited(_saveEqualizer());
    notifyListeners();
  }

  Future<void> _saveEqualizer() async {
    await _store.setInt(_kEqPreampKey, preamp);
    await _store.setStringList(_kEqBandsKey, [
      for (final band in eqBands) "$band",
    ]);
    await _store.setBool(_kEqEnabledKey, eqEnabled);
    await _store.setBool(_kEqAutoKey, eqAuto);
  }

  /// Restores the saved EQ settings and hands them to the audio engine.
  Future<void> loadEqualizer() async {
    preamp = (_store.getInt(_kEqPreampKey) ?? Equalizer.neutral).clamp(0, 63);
    final bands = _store.getStringList(_kEqBandsKey) ?? const [];
    for (var i = 0; i < eqBands.length && i < bands.length; i++) {
      eqBands[i] = (int.tryParse(bands[i]) ?? Equalizer.neutral).clamp(0, 63);
    }
    eqEnabled = _store.getBool(_kEqEnabledKey) ?? false;
    eqAuto = _store.getBool(_kEqAutoKey) ?? false;
    _engine.setEqualizer(enabled: eqEnabled, preamp: preamp, bands: eqBands);
    notifyListeners();
  }

  void toggleEq() {
    setEqOpen(!eqOpen);
  }

  void setEqOpen(bool value) {
    if (eqOpen == value) return;
    eqOpen = value;
    unawaited(_saveEqOpen(value));
    notifyListeners();
  }

  void setMainOpen(bool value) {
    if (mainOpen == value) return;
    mainOpen = value;
    unawaited(_saveBool(_kMainOpenKey, value));
    notifyListeners();
  }

  static bool loadMainOpen(KeyValueStore store) {
    return store.getBool(_kMainOpenKey) ?? true;
  }

  void togglePlaylist() {
    setPlOpen(!plOpen);
  }

  void setPlOpen(bool value) {
    if (plOpen == value) return;
    plOpen = value;
    unawaited(_savePlOpen(value));
    notifyListeners();
  }

  void setVideoOpen(bool value) {
    if (videoOpen == value) return;
    videoOpen = value;
    unawaited(_saveBool(_kVideoOpenKey, value));
    notifyListeners();
  }

  void setLibraryOpen(bool value) {
    if (libraryOpen == value) return;
    libraryOpen = value;
    unawaited(_saveBool(_kLibraryOpenKey, value));
    notifyListeners();
  }

  void setAlbumArtOpen(bool value) {
    if (albumArtOpen == value) return;
    albumArtOpen = value;
    unawaited(_saveBool(_kAlbumArtOpenKey, value));
    notifyListeners();
  }

  @override
  void toggleTimeRemaining() {
    timeRemaining = !timeRemaining;
    unawaited(_saveBool(_kTimeRemainingKey, timeRemaining));
    notifyListeners();
  }

  @override
  void setTimeRemaining(bool value) {
    if (timeRemaining == value) return;
    timeRemaining = value;
    unawaited(_saveBool(_kTimeRemainingKey, value));
    notifyListeners();
  }

  /// Applies an EQ preset (preamp plus the 10 bands).
  void applyEq(int preampValue, List<int> bands) {
    preamp = preampValue.clamp(0, 63);
    for (var i = 0; i < eqBands.length && i < bands.length; i++) {
      eqBands[i] = bands[i].clamp(0, 63);
    }
    _eqChanged();
  }

  @override
  void toggleWindowShade() {
    windowShade = !windowShade;
    unawaited(_saveWindowShade(windowShade));
    notifyListeners();
  }

  /// Whether the Video window alone stays on top (when [alwaysOnTop] is
  /// off).
  bool videoAlwaysOnTop = false;

  /// Always on top for every window; from the Video window's own state, it
  /// goes to every window (and from every window, to none).
  @override
  void toggleAlwaysOnTop() => _setOnTop(all: !alwaysOnTop, video: false);

  /// The Video window's entry: that window alone, or none (from every
  /// window too).
  void toggleVideoAlwaysOnTop() {
    final on = alwaysOnTop || videoAlwaysOnTop;
    _setOnTop(all: false, video: !on);
  }

  void _setOnTop({required bool all, required bool video}) {
    if (alwaysOnTop == all && videoAlwaysOnTop == video) return;
    alwaysOnTop = all;
    videoAlwaysOnTop = video;
    unawaited(_saveAlwaysOnTop(all));
    unawaited(_saveVideoAlwaysOnTop(video));
    notifyListeners();
  }

  Future<void> _saveVideoAlwaysOnTop(bool value) async {
    await _store.setBool(_kVideoAlwaysOnTopKey, value);
  }

  void setAlwaysOnTop(bool value) {
    if (alwaysOnTop == value) return;
    alwaysOnTop = value;
    unawaited(_saveAlwaysOnTop(value));
    notifyListeners();
  }

  @override
  void setUiScale(double value) {
    final clamped = value.clamp(1.0, 2.0);
    if (clamped == _uiScale) return;
    _uiScale = clamped;
    unawaited(_saveUiScale(clamped));
    notifyListeners();
  }

  void toggleUiScale() {
    setUiScale(_uiScale == 1.0 ? 2.0 : 1.0);
  }

  @override
  @override
  void toggleEqShade() {
    eqShade = !eqShade;
    unawaited(_saveEqShade(eqShade));
    notifyListeners();
  }

  @override
  void togglePlShade() {
    plShade = !plShade;
    unawaited(_savePlShade(plShade));
    notifyListeners();
  }

  /// Whether every window that can be shaded (main, EQ, playlist) is shaded.
  bool get allShadesShaded => windowShade && eqShade && plShade;

  /// Shades or unshades every window that supports it.
  void toggleAllShades() {
    final shade = !allShadesShaded;
    var changed = false;
    if (windowShade != shade) {
      windowShade = shade;
      unawaited(_saveWindowShade(shade));
      changed = true;
    }
    if (eqShade != shade) {
      eqShade = shade;
      unawaited(_saveEqShade(shade));
      changed = true;
    }
    if (plShade != shade) {
      plShade = shade;
      unawaited(_savePlShade(shade));
      changed = true;
    }
    if (changed) notifyListeners();
  }

  Future<void> _saveBool(String key, bool value) async {
    await _store.setBool(key, value);
  }

  static bool _loadBool(KeyValueStore store, String key) {
    return store.getBool(key) ?? false;
  }

  static bool loadVideoOpen(KeyValueStore store) =>
      _loadBool(store, _kVideoOpenKey);

  static bool loadLibraryOpen(KeyValueStore store) =>
      _loadBool(store, _kLibraryOpenKey);

  static bool loadAlbumArtOpen(KeyValueStore store) =>
      _loadBool(store, _kAlbumArtOpenKey);

  static bool loadTimeRemaining(KeyValueStore store) =>
      _loadBool(store, _kTimeRemainingKey);

  Future<void> _saveWindowShade(bool value) async {
    await _store.setBool(_kWindowShadeKey, value);
  }

  Future<void> _saveAlwaysOnTop(bool value) async {
    await _store.setBool(_kAlwaysOnTopKey, value);
  }

  Future<void> _saveEqOpen(bool value) async {
    await _store.setBool(_kEqOpenKey, value);
  }

  Future<void> _saveEqShade(bool value) async {
    await _store.setBool(_kEqShadeKey, value);
  }

  Future<void> _savePlOpen(bool value) async {
    await _store.setBool(_kPlOpenKey, value);
  }

  Future<void> _savePlShade(bool value) async {
    await _store.setBool(_kPlShadeKey, value);
  }

  Future<void> _saveUiScale(double value) async {
    await _store.setDouble(_kUiScaleKey, value);
  }

  static bool loadWindowShade(KeyValueStore store) {
    return store.getBool(_kWindowShadeKey) ?? false;
  }

  static bool loadAlwaysOnTop(KeyValueStore store) {
    return store.getBool(_kAlwaysOnTopKey) ?? false;
  }

  static bool loadEqOpen(KeyValueStore store, {bool fallback = false}) {
    return store.getBool(_kEqOpenKey) ?? fallback;
  }

  static bool loadEqShade(KeyValueStore store) {
    return store.getBool(_kEqShadeKey) ?? false;
  }

  static bool loadPlOpen(KeyValueStore store, {bool fallback = false}) {
    return store.getBool(_kPlOpenKey) ?? fallback;
  }

  static bool loadPlShade(KeyValueStore store) {
    return store.getBool(_kPlShadeKey) ?? false;
  }

  static double loadUiScale(KeyValueStore store) {
    return (store.getDouble(_kUiScaleKey) ?? 1.0).clamp(1.0, 3.0);
  }

  /// The name of the active skin, or `null` when the default (Base) applies.
  static String? loadActiveSkin(KeyValueStore store) {
    return store.getString(_kActiveSkinKey);
  }

  /// Persists the active skin name; `null` restores the default.
  static Future<void> saveActiveSkin(KeyValueStore store, String? name) async {
    if (name == null) {
      await store.remove(_kActiveSkinKey);
    } else {
      await store.setString(_kActiveSkinKey, name);
    }
  }

  /// Loads the saved top-left position of the window named [window]
  /// (`"main"`, `"eq"`, or `"pl"`), or `null` when never moved.
  static (double, double)? loadWindowPos(KeyValueStore store, String window) {
    final x = store.getDouble(_windowPosKey(window, "x"));
    final y = store.getDouble(_windowPosKey(window, "y"));
    if (x == null || y == null) return null;
    return (x, y);
  }

  /// Persists the top-left position of the window named [window].
  static Future<void> saveWindowPos(
    KeyValueStore store,
    String window,
    double x,
    double y,
  ) async {
    await store.setDouble(_windowPosKey(window, "x"), x);
    await store.setDouble(_windowPosKey(window, "y"), y);
  }

  /// Loads the saved size (width, height) of the window named [window], or
  /// `null` when never resized.
  static (double, double)? loadWindowSize(KeyValueStore store, String window) {
    final w = store.getDouble(_windowSizeKey(window, "w"));
    final h = store.getDouble(_windowSizeKey(window, "h"));
    if (w == null || h == null) return null;
    return (w, h);
  }

  /// Persists the size (width, height) of the window named [window].
  static Future<void> saveWindowSize(
    KeyValueStore store,
    String window,
    double w,
    double h,
  ) async {
    await store.setDouble(_windowSizeKey(window, "w"), w);
    await store.setDouble(_windowSizeKey(window, "h"), h);
  }

  /// Follows the playback position for the display and seek bar.
  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (_startingRequest == _playRequest) return;
      final video = this.video;
      final onVideo = video != null && video.active;
      final elapsed = casting
          ? cast!.position
          : onVideo
          ? video.position
          : _engine.position;
      final total = playlist.currentEntry?.duration;
      if (playing &&
          total != null &&
          total > Duration.zero &&
          elapsed >= total + overrunGrace) {
        _onTrackFinished(_playRequest);
        return;
      }
      if (playing &&
          total != null &&
          total > Duration.zero &&
          !onVideo &&
          !casting &&
          _maybeCrossfade(elapsed, total)) {
        return;
      }
      if (playing &&
          total != null &&
          total > Duration.zero &&
          playedEnough(elapsed, total)) {
        _countPlay();
      }
      if (playing && (elapsed - _lastReported).abs() >= progressInterval) {
        _reportProgress(position: elapsed);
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
    if (playing || paused) _reportProgress();
    _stopTicker();
    _cast?.removeListener(_followCastVolume);
    _engine.streamInfo.removeListener(_streamInfoChanged);
    _engine.loading.removeListener(_engineLoadingChanged);
    unawaited(_engine.stop());
    _engine.dispose();
    video?.dispose();
    playlist.removeListener(notifyListeners);
    playlist.dispose();
    buffering.removeListener(_bufferingChanged);
    buffering.dispose();
    stopRequests.dispose();
    streamLoading.dispose();
    super.dispose();
  }
}
