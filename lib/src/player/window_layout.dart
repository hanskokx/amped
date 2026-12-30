import "package:flutter/foundation.dart";

import "window_layout_state.dart";
import "window_layout_store.dart";

/// Which windows are open, shaded and on top, and how large they are drawn. A
/// change is saved and notifies.
class WindowLayout extends ChangeNotifier {
  /// The layout [initial], whose changes go to [store].
  WindowLayout({
    required this._store,
    required WindowLayoutState initial,
  }) : _eqOpen = initial.eqOpen,
       _eqShade = initial.eqShade,
       _mainOpen = initial.mainOpen,
       _plOpen = initial.plOpen,
       _plShade = initial.plShade,
       _windowShade = initial.windowShade,
       _alwaysOnTop = initial.alwaysOnTop,
       _videoAlwaysOnTop = initial.videoAlwaysOnTop,
       _videoOpen = initial.videoOpen,
       _libraryOpen = initial.libraryOpen,
       _albumArtOpen = initial.albumArtOpen,
       _timeRemaining = initial.timeRemaining,
       _uiScale = _clampScale(initial.uiScale);

  final WindowLayoutStore _store;

  bool _eqOpen;
  bool _eqShade;
  bool _mainOpen;
  bool _plOpen;
  bool _plShade;
  bool _windowShade;
  bool _alwaysOnTop;
  bool _videoAlwaysOnTop;
  bool _videoOpen;
  bool _libraryOpen;
  bool _albumArtOpen;
  bool _timeRemaining;
  double _uiScale;

  /// Whether the Equalizer window is open.
  bool get eqOpen => _eqOpen;

  /// Whether the Equalizer window is shaded.
  bool get eqShade => _eqShade;

  /// Whether the main window is shown (`config_mw_open`; Alt+W).
  bool get mainOpen => _mainOpen;

  /// Whether the Playlist Editor is open.
  bool get plOpen => _plOpen;

  /// Whether the Playlist Editor is shaded.
  bool get plShade => _plShade;

  /// Whether the main window is shaded.
  bool get windowShade => _windowShade;

  /// Whether every window stays on top.
  bool get alwaysOnTop => _alwaysOnTop;

  /// Whether the Video window alone stays on top (when [alwaysOnTop] is
  /// off).
  bool get videoAlwaysOnTop => _videoAlwaysOnTop;

  /// Whether the Video window is open.
  bool get videoOpen => _videoOpen;

  /// Whether the Media Library window is open.
  bool get libraryOpen => _libraryOpen;

  /// Whether the Album Art window is open (gen_classicart `wnd_open`).
  bool get albumArtOpen => _albumArtOpen;

  /// Whether the time display counts down (`config_timeleftmode`).
  bool get timeRemaining => _timeRemaining;

  /// The window scaling factor (1.0 to 2.0) from the Window menu.
  double get uiScale => _uiScale;

  /// Whether every window that can be shaded (main, EQ, playlist) is shaded.
  bool get allShadesShaded => _windowShade && _eqShade && _plShade;

  /// Sets [eqOpen].
  void setEqOpen(bool value) {
    if (_eqOpen == value) return;
    _eqOpen = value;
    _store.saveEqOpen(value);
    notifyListeners();
  }

  /// Sets [mainOpen].
  void setMainOpen(bool value) {
    if (_mainOpen == value) return;
    _mainOpen = value;
    _store.saveMainOpen(value);
    notifyListeners();
  }

  /// Sets [plOpen].
  void setPlOpen(bool value) {
    if (_plOpen == value) return;
    _plOpen = value;
    _store.savePlOpen(value);
    notifyListeners();
  }

  /// Sets [alwaysOnTop].
  void setAlwaysOnTop(bool value) {
    if (_alwaysOnTop == value) return;
    _alwaysOnTop = value;
    _store.saveAlwaysOnTop(value);
    notifyListeners();
  }

  /// Sets [videoOpen].
  void setVideoOpen(bool value) {
    if (_videoOpen == value) return;
    _videoOpen = value;
    _store.saveVideoOpen(value);
    notifyListeners();
  }

  /// Sets [libraryOpen].
  void setLibraryOpen(bool value) {
    if (_libraryOpen == value) return;
    _libraryOpen = value;
    _store.saveLibraryOpen(value);
    notifyListeners();
  }

  /// Sets [albumArtOpen].
  void setAlbumArtOpen(bool value) {
    if (_albumArtOpen == value) return;
    _albumArtOpen = value;
    _store.saveAlbumArtOpen(value);
    notifyListeners();
  }

  /// Sets [timeRemaining].
  void setTimeRemaining(bool value) {
    if (_timeRemaining == value) return;
    _timeRemaining = value;
    _store.saveTimeRemaining(value);
    notifyListeners();
  }

  /// Switches the time display between elapsed and remaining time.
  void toggleTimeRemaining() => setTimeRemaining(!_timeRemaining);

  /// Always on top for every window; from the Video window's own state, it
  /// goes to every window (and from every window, to none).
  void toggleAlwaysOnTop() => _setOnTop(all: !_alwaysOnTop, video: false);

  /// The Video window's entry: that window alone, or none (from every
  /// window too).
  void toggleVideoAlwaysOnTop() {
    final bool on = _alwaysOnTop || _videoAlwaysOnTop;
    _setOnTop(all: false, video: !on);
  }

  void _setOnTop({required bool all, required bool video}) {
    if (_alwaysOnTop == all && _videoAlwaysOnTop == video) return;
    _alwaysOnTop = all;
    _videoAlwaysOnTop = video;
    _store
      ..saveAlwaysOnTop(all)
      ..saveVideoAlwaysOnTop(video);
    notifyListeners();
  }

  /// Sets [uiScale] to [value], clamped to what the windows can have.
  void setUiScale(double value) {
    final double clamped = _clampScale(value);
    if (clamped == _uiScale) return;
    _uiScale = clamped;
    _store.saveUiScale(clamped);
    notifyListeners();
  }

  /// Switches between the original size and double size.
  void toggleUiScale() => setUiScale(_uiScale == 1 ? 2 : 1);

  /// Shades or unshades the main window.
  void toggleWindowShade() {
    _shadeMain(!_windowShade);
    notifyListeners();
  }

  /// Shades or unshades the Equalizer window.
  void toggleEqShade() {
    _shadeEq(!_eqShade);
    notifyListeners();
  }

  /// Shades or unshades the Playlist Editor.
  void togglePlShade() {
    _shadePl(!_plShade);
    notifyListeners();
  }

  /// Shades every window that supports it, or unshades them when all are
  /// shaded.
  void toggleAllShades() {
    final bool shade = !allShadesShaded;
    if (_windowShade != shade) _shadeMain(shade);
    if (_eqShade != shade) _shadeEq(shade);
    if (_plShade != shade) _shadePl(shade);
    notifyListeners();
  }

  void _shadeMain(bool value) {
    _windowShade = value;
    _store.saveWindowShade(value);
  }

  void _shadeEq(bool value) {
    _eqShade = value;
    _store.saveEqShade(value);
  }

  void _shadePl(bool value) {
    _plShade = value;
    _store.savePlShade(value);
  }

  static double _clampScale(double value) => value.clamp(1, 2);
}
