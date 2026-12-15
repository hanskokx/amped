import "dart:math";

import "package:amped_notifications/amped_notifications.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart" show visibleForTesting;
import "package:flutter/painting.dart";
import "package:window_dock/window_dock.dart";

import "window_state.dart";

/// Where the skinned windows sit on the screen and what shape they have: the
/// notifier's place, each window's native shape and the layouts' limits at
/// the display's size.
class WindowGeometry {
  WindowGeometry({
    required this.dock,
    required this.windowState,
    required this._skin,
    required this._scripts,
    required this._position,
    required this._ownNotifier,
    required this._changed,
    List<Rect> Function()? workAreas,
  }) : _workAreas = workAreas ?? NativeScreen.workAreas;

  final DockManager<SkinWindow> dock;
  final WindowState windowState;
  final Skin Function() _skin;
  final WasabiScriptRuntime? Function() _scripts;
  final NotificationPosition Function() _position;
  final bool Function() _ownNotifier;
  final void Function() _changed;

  /// The screens' usable areas.
  final List<Rect> Function() _workAreas;

  /// Where on the main window's screen the own notification appears: the
  /// chosen position, inside the work area.
  Offset ownNotifierOrigin(Size size) {
    final areas = _workAreas();
    final mainRect = dock.rectOf(SkinWindow.main);
    final area =
        (mainRect == null ? null : DockGeometry.workAreaFor(mainRect, areas)) ??
        (areas.isEmpty ? const Rect.fromLTWH(0, 0, 1280, 800) : areas.first);
    return _position().originIn(area, size);
  }

  /// Puts the notifier's window where its script put its layout
  /// (`Layout.resize`, in screen pixels).
  void placeNotifier() {
    if (!windowState.controllers.containsKey(SkinWindow.notifier)) return;
    final layout = _skin().modern?.layout(SkinWindow.notifier);
    final current = dock.rectOf(SkinWindow.notifier);
    if (current != null && _ownNotifier()) {
      final size = windowState.scaled(SkinWindow.notifier);
      final rect = ownNotifierOrigin(size) & size;
      if (rect != current) dock.setRect(SkinWindow.notifier, rect);
      return;
    }
    if (layout == null || current == null) return;
    // The skin's script says where it wants the notifier (Amped Modern:
    // the bottom-right corner, Graviton: its own position setting), and
    // slides or fades it there. Until it says, Preferences' position does.
    final size = layout.windowSize;
    final x = layout.root.optInt("x");
    final y = layout.root.optInt("y");
    final origin = x == null || y == null
        ? ownNotifierOrigin(size)
        : _notifierArea().topLeft + Offset(x.toDouble(), y.toDouble());
    final rect = origin & size;
    if (rect != current) dock.setRect(SkinWindow.notifier, rect);
    // A notifier that slides off the screen fades as it goes: the window
    // cannot be clipped by the screen's edge (or kept above the menu bar)
    // the way the classic player's was.
    final area = _notifierArea();
    final visible = rect.intersect(area);
    final fade = rect.isEmpty
        ? 1.0
        : visible.isEmpty
        ? 0.0
        : visible.width * visible.height / (rect.width * rect.height);
    if ((fade - _notifierFade).abs() > 0.02) {
      _notifierFade = fade;
      _changed();
    }
  }

  /// How much of the skin's notifier is on the screen, 1 to 0.
  double get notifierFade => _notifierFade;
  double _notifierFade = 1;

  /// The work area of the main window's screen: what a skin's notifier
  /// script reads as the viewport.
  Rect _notifierArea() {
    final areas = _workAreas();
    final mainRect = dock.rectOf(SkinWindow.main);
    return (mainRect == null
            ? null
            : DockGeometry.workAreaFor(mainRect, areas)) ??
        (areas.isEmpty ? const Rect.fromLTWH(0, 0, 1280, 800) : areas.first);
  }

  /// Gives every skinned window the native shape of its skin region, so the
  /// pointer passes through its transparent parts (`SetWindowRgn` in Set.cpp).
  void applyShapes() {
    for (final window in windowState.controllers.keys) {
      final layout = _skin().modern?.layout(window);
      final modern = _skin().modern;
      final region = modern == null
          ? _skin().shape(window)
          : modern.shape(
              window,
              companions: [
                if (layout != null)
                  for (final companion
                      in _scripts()?.companionsOf(layout) ??
                          const <(WasabiContainer, WasabiLayout)>[])
                    companion.$2,
              ],
            );
      // A shaped window may go past the screen's edge by the see-through
      // margin its shape leaves, so what shows reaches the edge.
      dock.setTransparentEdges(
        window,
        transparentEdges(
          region,
          windowState.baseSize(window),
          windowState.scaleOf(window),
        ),
      );
      dock
          .nativeWindowOf(window)
          ?.setShape(
            region == null
                ? null
                : [
                    for (final polygon in region)
                      [
                        for (final point in polygon)
                          point * windowState.scaleOf(window),
                      ],
                  ],
          );
    }
  }

  /// The margins of a window (unscaled [size], shown at [scale]) that its
  /// shape [region] leaves empty, in screen pixels.
  @visibleForTesting
  static EdgeInsets transparentEdges(
    List<List<Offset>>? region,
    Size size,
    double scale,
  ) {
    if (region == null || region.isEmpty || size.isEmpty) {
      return EdgeInsets.zero;
    }
    var left = size.width;
    var top = size.height;
    var right = 0.0;
    var bottom = 0.0;
    for (final polygon in region) {
      for (final point in polygon) {
        left = min(left, point.dx);
        top = min(top, point.dy);
        right = max(right, point.dx);
        bottom = max(bottom, point.dy);
      }
    }
    if (right <= left || bottom <= top) return EdgeInsets.zero;
    return EdgeInsets.fromLTRB(
      max(0, left) * scale,
      max(0, top) * scale,
      max(0, size.width - right) * scale,
      max(0, size.height - bottom) * scale,
    );
  }

  /// Holds the layouts' sizes (saved ones included) to what fits the
  /// display at the current scale: a size dragged out at one scale, or
  /// saved before the display changed, must not leave a window larger than
  /// the screen after double size.
  void fitLayoutsToDisplay(ModernSkin modern) {
    final areas = _workAreas();
    if (areas.isEmpty) return;
    for (final window in SkinWindow.values) {
      final container = modern.container(window);
      if (container == null || window == SkinWindow.notifier) continue;
      final rect = dock.rectOf(window);
      final area =
          (rect == null ? null : DockGeometry.workAreaFor(rect, areas)) ??
          areas.first;
      final scale = windowState.scaleOf(window);
      final limit = Size(
        (area.width / scale).floorToDouble(),
        (area.height / scale).floorToDouble(),
      );
      for (final layout in container.layouts) {
        final size = layout.size;
        if (size.width <= limit.width && size.height <= limit.height) continue;
        modern.resizeLayout(
          container,
          layout,
          Size(min(size.width, limit.width), min(size.height, limit.height)),
        );
        _scripts()?.layoutResized(layout);
      }
    }
  }
}
