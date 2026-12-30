import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";

import "window_layout.dart";

/// Forwards to [layout].
mixin LayoutDelegate implements ClassicPlayer, PlaybackSettings {
  /// Which windows are open, shaded and on top.
  WindowLayout get layout;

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
}
