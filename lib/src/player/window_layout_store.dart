import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";

import "setting_saver.dart";
import "window_layout_state.dart";

/// Keeps the window layout between runs.
class WindowLayoutStore {
  /// Keeps the layout in [store].
  WindowLayoutStore({required this._store})
    : _saver = SettingSaver(store: _store, module: _module);

  static const String _module = "WindowLayoutStore";
  static const String _eqOpenKey = "amped.eq_open";
  static const String _eqShadeKey = "amped.eq_shade";
  static const String _mainOpenKey = "amped.main_open";
  static const String _plOpenKey = "amped.pl_open";
  static const String _plShadeKey = "amped.pl_shade";
  static const String _windowShadeKey = "amped.window_shade";
  static const String _alwaysOnTopKey = "amped.always_on_top";
  static const String _videoAlwaysOnTopKey = "amped.video_always_on_top";
  static const String _videoOpenKey = "amped.video_open";
  static const String _libraryOpenKey = "amped.library_open";
  static const String _albumArtOpenKey = "amped.albumart_open";
  static const String _timeRemainingKey = "amped.time_remaining";
  static const String _uiScaleKey = "amped.ui_scale";

  final KeyValueStore _store;
  final SettingSaver _saver;

  /// The layout the last run left.
  WindowLayoutState read() => WindowLayoutState(
    eqOpen: _flag(_eqOpenKey),
    eqShade: _flag(_eqShadeKey),
    mainOpen: _flag(_mainOpenKey, fallback: true),
    plOpen: _flag(_plOpenKey),
    plShade: _flag(_plShadeKey),
    windowShade: _flag(_windowShadeKey),
    alwaysOnTop: _flag(_alwaysOnTopKey),
    videoAlwaysOnTop: _flag(_videoAlwaysOnTopKey),
    videoOpen: _flag(_videoOpenKey),
    libraryOpen: _flag(_libraryOpenKey),
    albumArtOpen: _flag(_albumArtOpenKey),
    timeRemaining: _flag(_timeRemainingKey),
    uiScale: (_store.getDouble(_uiScaleKey) ?? 1).clamp(1, 3),
  );

  /// The layout for a phone, where the Equalizer and the Playlist Editor are
  /// open unless they were closed. What only a desktop has keeps its default,
  /// since the settings may be a desktop's, restored from a backup.
  WindowLayoutState readHandheld() => WindowLayoutState(
    eqOpen: _flag(_eqOpenKey, fallback: true),
    eqShade: _flag(_eqShadeKey),
    plOpen: _flag(_plOpenKey, fallback: true),
    plShade: _flag(_plShadeKey),
    windowShade: _flag(_windowShadeKey),
    videoAlwaysOnTop: _flag(_videoAlwaysOnTopKey),
    albumArtOpen: _flag(_albumArtOpenKey),
    timeRemaining: _flag(_timeRemainingKey),
  );

  /// The saved top-left position of the window named [window] (`"main"`,
  /// `"eq"`, or `"pl"`), or `null` when never moved.
  (double, double)? position(String window) => _pair(window, "x", "y");

  /// The saved size (width, height) of the window named [window], or `null`
  /// when never resized.
  (double, double)? size(String window) => _pair(window, "w", "h");

  /// Saves the size of the window named [window].
  FutureResult<void, AppError> saveSize(
    String window,
    double width,
    double height,
  ) => Guard.run(
    () async {
      await _store.setDouble(_windowKey(window, "w"), width);
      await _store.setDouble(_windowKey(window, "h"), height);
    },
    module: _module,
    method: "saveSize",
  );

  /// Saves [WindowLayoutState.eqOpen].
  void saveEqOpen(bool value) => _saveFlag(_eqOpenKey, value, "saveEqOpen");

  /// Saves [WindowLayoutState.eqShade].
  void saveEqShade(bool value) => _saveFlag(_eqShadeKey, value, "saveEqShade");

  /// Saves [WindowLayoutState.mainOpen].
  void saveMainOpen(bool value) =>
      _saveFlag(_mainOpenKey, value, "saveMainOpen");

  /// Saves [WindowLayoutState.plOpen].
  void savePlOpen(bool value) => _saveFlag(_plOpenKey, value, "savePlOpen");

  /// Saves [WindowLayoutState.plShade].
  void savePlShade(bool value) => _saveFlag(_plShadeKey, value, "savePlShade");

  /// Saves [WindowLayoutState.windowShade].
  void saveWindowShade(bool value) =>
      _saveFlag(_windowShadeKey, value, "saveWindowShade");

  /// Saves [WindowLayoutState.alwaysOnTop].
  void saveAlwaysOnTop(bool value) =>
      _saveFlag(_alwaysOnTopKey, value, "saveAlwaysOnTop");

  /// Saves [WindowLayoutState.videoAlwaysOnTop].
  void saveVideoAlwaysOnTop(bool value) =>
      _saveFlag(_videoAlwaysOnTopKey, value, "saveVideoAlwaysOnTop");

  /// Saves [WindowLayoutState.videoOpen].
  void saveVideoOpen(bool value) =>
      _saveFlag(_videoOpenKey, value, "saveVideoOpen");

  /// Saves [WindowLayoutState.libraryOpen].
  void saveLibraryOpen(bool value) =>
      _saveFlag(_libraryOpenKey, value, "saveLibraryOpen");

  /// Saves [WindowLayoutState.albumArtOpen].
  void saveAlbumArtOpen(bool value) =>
      _saveFlag(_albumArtOpenKey, value, "saveAlbumArtOpen");

  /// Saves [WindowLayoutState.timeRemaining].
  void saveTimeRemaining(bool value) =>
      _saveFlag(_timeRemainingKey, value, "saveTimeRemaining");

  /// Saves [WindowLayoutState.uiScale].
  void saveUiScale(double value) {
    Arcane.log(
      "Saving the scale of the windows",
      level: Level.debug,
      module: _module,
      method: "saveUiScale",
      metadata: {"scale": "$value"},
    );
    _saver.save(
      (store) => store.setDouble(_uiScaleKey, value),
      method: "saveUiScale",
    );
  }

  bool _flag(String key, {bool fallback = false}) =>
      _store.getBool(key) ?? fallback;

  void _saveFlag(String key, bool value, String method) {
    Arcane.log(
      "Saving a change of the window layout",
      level: Level.debug,
      module: _module,
      method: method,
      metadata: {"value": "$value"},
    );
    _saver.save((store) => store.setBool(key, value), method: method);
  }

  (double, double)? _pair(String window, String first, String second) {
    final double? a = _store.getDouble(_windowKey(window, first));
    final double? b = _store.getDouble(_windowKey(window, second));
    return a == null || b == null ? null : (a, b);
  }

  /// The key of a window's position (`x`, `y`) or size (`w`, `h`).
  static String _windowKey(String window, String axis) =>
      "amped.window_${window}_$axis";
}
