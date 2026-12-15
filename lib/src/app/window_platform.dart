import "dart:ui";

import "package:flutter/rendering.dart" show BoxConstraints;
import "package:window_dock/window_dock.dart";

/// How the app reaches the native windows and screens: the real ones, or
/// stand-ins a test gives.
class WindowPlatform {
  const WindowPlatform({
    this.nativeOf = NativeWindow.of,
    this.createWindow = AppWindowController.new,
    this.workAreas = NativeScreen.workAreas,
    this.cursor = NativeScreen.cursorPosition,
    this.showMenu = NativeMenu.show,
  });

  /// The native window behind a controller.
  final NativeWindow Function(AppWindowController) nativeOf;

  /// Makes a window.
  final AppWindowController Function({
    required Size size,
    BoxConstraints? constraints,
    String? title,
    AppWindowDelegate? delegate,
  })
  createWindow;

  /// The screens' usable areas.
  final List<Rect> Function() workAreas;

  /// Where the pointer is.
  final Offset Function() cursor;

  /// Shows a popup menu at a position, and says whether an item was chosen.
  final bool Function(
    List<NativeMenuItem> items,
    Offset position, {
    double opacity,
  })
  showMenu;
}
