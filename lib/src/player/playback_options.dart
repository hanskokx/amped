import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/foundation.dart";

import "setting_saver.dart";

/// How playback behaves: what resumes by itself, when the Video window opens
/// and closes, crossfading, and what the classic visualization shows. A change
/// is saved and notifies.
class PlaybackOptions extends ChangeNotifier {
  /// The defaults, until [load] restores the options kept in [store].
  PlaybackOptions({required this._store})
    : _saver = SettingSaver(store: _store, module: _module);

  static const String _module = "PlaybackOptions";
  static const String _videoAutoResumeKey = "amped.video_auto_resume";
  static const String _videoAutoOpenKey = "amped.video_autoopen";
  static const String _videoAutoCloseKey = "amped.video_autoclose";
  static const String _videoStopOnCloseKey = "amped.video_stopclose";
  static const String _autoResumeKey = "amped.auto_resume";
  static const String _crossfadeKey = "amped.crossfade";
  static const String _keepPitchKey = "amped.keep_pitch";
  static const String _actualTimeKey = "amped.actual_time";
  static const String _classicVisKey = "amped.classic_vis";

  final KeyValueStore _store;
  final SettingSaver _saver;

  bool _videoAutoResume = true;
  bool _videoAutoOpen = true;
  bool _videoAutoClose = true;
  bool _videoStopOnClose = true;
  bool _autoResume = true;
  bool _crossfade = false;
  bool _keepPitch = true;
  bool _actualTime = false;
  ClassicVisOptions _classicVis = const ClassicVisOptions();

  /// Whether a video continues where it was left off without asking
  /// (`video_auto_resume`).
  bool get videoAutoResume => _videoAutoResume;

  /// Whether the Video window opens when a video starts
  /// (`config_video_autoopen`).
  bool get videoAutoOpen => _videoAutoOpen;

  /// Whether the Video window closes when the video stops
  /// (`config_video_autoclose`).
  bool get videoAutoClose => _videoAutoClose;

  /// Whether closing the Video window stops a playing video
  /// (`config_video_stopclose`); the sound plays on otherwise.
  bool get videoStopOnClose => _videoStopOnClose;

  /// Whether a podcast episode or audiobook continues where it was left off
  /// without asking. When off, the app asks first.
  bool get autoResume => _autoResume;

  /// Whether a track fades into the next as it ends (`Enable crossfading`
  /// in the Audio options, which modern skins bind toggles to).
  bool get crossfade => _crossfade;

  /// Whether changing the playback speed keeps the pitch of the track
  /// (`keep_pitch`). When off, faster speeds raise the pitch and slower
  /// speeds lower it.
  bool get keepPitch => _keepPitch;

  /// Whether the time displays count the real (wall-clock) seconds the track
  /// takes instead of the track's own (`actual_time`).
  bool get actualTime => _actualTime;

  /// The main window's classic visualization options.
  ClassicVisOptions get classicVis => _classicVis;

  /// Sets [videoAutoResume].
  void setVideoAutoResume(bool value) {
    if (_videoAutoResume == value) return;
    _videoAutoResume = value;
    _changed(_videoAutoResumeKey, value, "setVideoAutoResume");
  }

  /// Sets [videoAutoOpen].
  void setVideoAutoOpen(bool value) {
    if (_videoAutoOpen == value) return;
    _videoAutoOpen = value;
    _changed(_videoAutoOpenKey, value, "setVideoAutoOpen");
  }

  /// Sets [videoAutoClose].
  void setVideoAutoClose(bool value) {
    if (_videoAutoClose == value) return;
    _videoAutoClose = value;
    _changed(_videoAutoCloseKey, value, "setVideoAutoClose");
  }

  /// Sets [videoStopOnClose].
  void setVideoStopOnClose(bool value) {
    if (_videoStopOnClose == value) return;
    _videoStopOnClose = value;
    _changed(_videoStopOnCloseKey, value, "setVideoStopOnClose");
  }

  /// Sets [autoResume].
  void setAutoResume(bool value) {
    if (_autoResume == value) return;
    _autoResume = value;
    _changed(_autoResumeKey, value, "setAutoResume");
  }

  /// Sets [crossfade].
  void setCrossfade(bool value) {
    if (_crossfade == value) return;
    _crossfade = value;
    _changed(_crossfadeKey, value, "setCrossfade");
  }

  /// Sets [keepPitch].
  void setKeepPitch(bool value) {
    if (_keepPitch == value) return;
    _keepPitch = value;
    _changed(_keepPitchKey, value, "setKeepPitch");
  }

  /// Sets [actualTime].
  void setActualTime(bool value) {
    if (_actualTime == value) return;
    _actualTime = value;
    _changed(_actualTimeKey, value, "setActualTime");
  }

  /// Sets [classicVis]. The same options again are saved, and notify, again.
  void setClassicVis(ClassicVisOptions options) {
    Arcane.log(
      "Setting the classic visualization",
      level: Level.debug,
      module: _module,
      method: "setClassicVis",
      metadata: {"mode": options.mode.name},
    );
    _classicVis = options;
    _saver.save(
      (store) => store.setStringList(_classicVisKey, _encode(options)),
      method: "setClassicVis",
    );
    notifyListeners();
  }

  /// A click on the visualization: spectrum, oscilloscope, off, ...
  void cycleClassicVis() {
    const List<ClassicVisMode> modes = ClassicVisMode.values;
    final ClassicVisMode next =
        modes[(_classicVis.mode.index + 1) % modes.length];
    setClassicVis(_classicVis.copyWith(mode: next));
  }

  /// Restores the saved options.
  void load() {
    _videoAutoResume = _store.getBool(_videoAutoResumeKey) ?? true;
    _videoAutoOpen = _store.getBool(_videoAutoOpenKey) ?? true;
    _videoAutoClose = _store.getBool(_videoAutoCloseKey) ?? true;
    _videoStopOnClose = _store.getBool(_videoStopOnCloseKey) ?? true;
    _autoResume = _store.getBool(_autoResumeKey) ?? true;
    _crossfade = _store.getBool(_crossfadeKey) ?? false;
    _keepPitch = _store.getBool(_keepPitchKey) ?? true;
    _actualTime = _store.getBool(_actualTimeKey) ?? false;
    final List<String>? saved = _store.getStringList(_classicVisKey);
    if (saved != null && saved.length >= 8) _classicVis = _decode(saved);
    notifyListeners();
  }

  /// Saves [value] under [key] for [method], and notifies.
  void _changed(String key, bool value, String method) {
    Arcane.log(
      "Changing a playback option",
      level: Level.debug,
      module: _module,
      method: method,
      metadata: {"enabled": "$value"},
    );
    _saver.save((store) => store.setBool(key, value), method: method);
    notifyListeners();
  }

  static List<String> _encode(ClassicVisOptions options) => [
    "${options.mode.index}",
    "${options.analyzerStyle.index}",
    "${options.thinBands ? 1 : 0}",
    "${options.scopeStyle.index}",
    "${options.peaks ? 1 : 0}",
    "${options.falloff}",
    "${options.peakFalloff}",
    "${options.refresh}",
  ];

  /// The options in [saved], which has at least 8 values. One that is not a
  /// number counts as 0.
  static ClassicVisOptions _decode(List<String> saved) {
    int at(int i, int max) => (int.tryParse(saved[i]) ?? 0).clamp(0, max);
    return ClassicVisOptions(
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
}
