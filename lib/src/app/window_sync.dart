import "dart:async";

import "package:amped_skin/amped_skin.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:window_dock/window_dock.dart";

import "../player/player_state.dart";
import "dialog_manager.dart";
import "modern_scripts.dart";
import "skinned_windows.dart";
import "video_window.dart";
import "window_geometry.dart";
import "window_openness.dart";
import "window_state.dart";

/// Brings the windows up to date with the player and the skin: opens the ones
/// that should be open and shows or hides the others, sizes them, follows a
/// new UI scale, and gives every window its always-on-top and taskbar flags.
class WindowSync {
  WindowSync({
    required this.player,
    required this.windowState,
    required this.dock,
    required this.skinnedWindows,
    required this.geometry,
    required this.dialogs,
    required this.openness,
    required this.videoWindow,
    required this.modernScripts,
    required this._skin,
    required this._trayHidden,
    required this._ownNotifier,
    required this._skipTaskbar,
    NativeWindow Function(AppWindowController)? nativeOf,
  }) : _nativeOf = nativeOf ?? NativeWindow.of;

  /// How a native window is reached: the real one unless a test gives its
  /// own.
  final NativeWindow Function(AppWindowController) _nativeOf;

  final PlayerState player;
  final WindowState windowState;
  final DockManager<SkinWindow> dock;
  final SkinnedWindows skinnedWindows;
  final WindowGeometry geometry;
  final DialogManager dialogs;
  final WindowOpenness openness;
  final VideoWindow videoWindow;
  final ModernScripts modernScripts;

  final Skin Function() _skin;

  /// Whether every window but the notifier is hidden in the tray.
  final bool Function() _trayHidden;

  /// Whether the skin-independent notification stands in for the notifier.
  final bool Function() _ownNotifier;

  /// Whether the windows stay off the taskbar while a tray icon stands in.
  final bool Function() _skipTaskbar;

  /// Flutter shows a window once its first frame is drawn, which can be
  /// after the app hid it (the main window of a skin whose scripts draw it
  /// over another window): hides such a window again.
  void keepClosedHidden() {
    for (final window in windowState.controllers.keys) {
      if (dock.isVisible(window)) continue;
      final native = dock.nativeWindowOf(window);
      if (native != null && native.isVisible) native.hide();
    }
  }

  /// Opens, shows, hides and sizes the windows as the player and the skin
  /// say, follows a new UI scale, and sets the flags of every window.
  void follow() {
    for (final window in SkinWindow.values) {
      final open = window == SkinWindow.video
          ? videoWindow.shows
          : openness.hasOpenWindow(window) &&
                (!_trayHidden() || window == SkinWindow.notifier);
      if (open && !windowState.controllers.containsKey(window)) {
        skinnedWindows.create(window);
      } else if (windowState.controllers.containsKey(window) &&
          dock.isVisible(window) != open) {
        dock.setVisible(window, open);
      }
      final size = windowState.scaled(window);
      if (windowState.controllers.containsKey(window) &&
          dock.rectOf(window)!.size != size) {
        if (player.uiScale == windowState.scale) dock.resize(window, size);
      }
    }
    // A new skin may change the notifier's size: keep its corner on screen.
    if (_ownNotifier()) geometry.placeNotifier();
    if (player.uiScale != windowState.scale) {
      windowState.rescale(player.uiScale);
      // What was dragged out at one scale may not fit at the next.
      final modern = _skin();
      if (modern is ModernSkin) geometry.fitLayoutsToDisplay(modern);
      // A skin that sized itself to the screen did it in the old pixels.
      if (modernScripts.runtime?.sizesDependOnScale ?? false) {
        unawaited(modernScripts.start());
      }
    }
    for (final window in dock.windows) {
      dock.nativeWindowOf(window)?.setSkipTaskbar(_skipTaskbar());
      // The notifier always floats.
      if (window == SkinWindow.notifier) continue;
      dock
          .nativeWindowOf(window)
          ?.setAlwaysOnTop(skinnedWindows.staysOnTop(window));
      skinnedWindows.applyLayoutFlags(window);
    }
    for (final dialog in dialogs.windows.values) {
      _nativeOf(dialog)
        ..setAlwaysOnTop(player.alwaysOnTop)
        ..setSkipTaskbar(_skipTaskbar());
    }
  }
}
