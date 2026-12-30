/// Which windows are open, shaded and on top, and how large they are drawn, as
/// kept between runs.
class WindowLayoutState {
  /// The layout of a first run, but for what is given.
  const WindowLayoutState({
    this.eqOpen = false,
    this.eqShade = false,
    this.mainOpen = true,
    this.plOpen = false,
    this.plShade = false,
    this.windowShade = false,
    this.alwaysOnTop = false,
    this.videoAlwaysOnTop = false,
    this.videoOpen = false,
    this.libraryOpen = false,
    this.albumArtOpen = false,
    this.timeRemaining = false,
    this.uiScale = 1,
  });

  /// Whether the Equalizer window is open.
  final bool eqOpen;

  /// Whether the Equalizer window is shaded.
  final bool eqShade;

  /// Whether the main window is shown (`config_mw_open`; Alt+W).
  final bool mainOpen;

  /// Whether the Playlist Editor is open.
  final bool plOpen;

  /// Whether the Playlist Editor is shaded.
  final bool plShade;

  /// Whether the main window is shaded.
  final bool windowShade;

  /// Whether every window stays on top.
  final bool alwaysOnTop;

  /// Whether the Video window alone stays on top (when [alwaysOnTop] is
  /// off).
  final bool videoAlwaysOnTop;

  /// Whether the Video window is open.
  final bool videoOpen;

  /// Whether the Media Library window is open.
  final bool libraryOpen;

  /// Whether the Album Art window is open (gen_classicart `wnd_open`).
  final bool albumArtOpen;

  /// Whether the time display counts down (`config_timeleftmode`).
  final bool timeRemaining;

  /// The window scaling factor from the Window menu.
  final double uiScale;
}
