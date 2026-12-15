import "dart:math";
import "dart:ui";

import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/services.dart" show HardwareKeyboard;
import "package:window_dock/window_dock.dart";

import "../player/player_state.dart";
import "main_window_scale.dart";
import "skinned_windows.dart";
import "window_geometry.dart";
import "window_state.dart";

/// How the windows of a modern skin follow their layouts: a drag on a resize
/// handle (snapped to the screen and the windows beside it, kept within the
/// layout's limits and to the shape of a cover or a video), switching to
/// another layout, windowshade, and the scale of the main window.
class ModernLayouts {
  ModernLayouts({
    required this.player,
    required this.windowState,
    required this.dock,
    required this.geometry,
    required this.skinnedWindows,
    required this._skin,
    required this._scripts,
    required this._fitToAlbumArt,
    required this._fitToVideo,
    required this._isShaded,
    required this._toggleShade,
    required this._scriptsChanged,
    required this._playerChanged,
    required this._scheduleSave,
    required this._changed,
    List<Rect> Function()? workAreas,
  }) : _workAreas = workAreas ?? NativeScreen.workAreas;

  final PlayerState player;
  final WindowState windowState;
  final DockManager<SkinWindow> dock;
  final WindowGeometry geometry;
  final SkinnedWindows skinnedWindows;

  final List<Rect> Function() _workAreas;
  final Skin Function() _skin;
  final WasabiScriptRuntime? Function() _scripts;

  /// The Album Art window's size dragged to a size, or null for other
  /// windows, without a cover, or when the cover may stretch.
  final Size? Function(
    SkinWindow window,
    Size size,
    Size frame, {
    Size min,
    Size max,
  })
  _fitToAlbumArt;

  /// A modern video layout's size dragged to a size, kept to the picture.
  final Size? Function(WasabiLayout layout, Size size) _fitToVideo;

  final bool Function(SkinWindow window) _isShaded;

  /// Toggles the player's shade flag for [window].
  final void Function(SkinWindow window) _toggleShade;

  /// What the scripts changed in the windows is brought up to date.
  final VoidCallback _scriptsChanged;
  final VoidCallback _playerChanged;
  final VoidCallback _scheduleSave;
  final VoidCallback _changed;

  Skin get _current => _skin();

  /// A drag on a modern skin's resize handle: the layout and its window take
  /// [size] (layout pixels), which is remembered for the skin.
  void resize(String containerId, WasabiLayout layout, Size size) {
    final current = _current;
    if (current is! ModernSkin) return;
    final container = current.data.container(containerId);
    if (container == null) return;
    final window = current.windowForContainer(container.id);
    var snapped = window == null
        ? size
        : _snapSize(current, window, layout, size);
    final area = window == null
        ? null
        : wasabiAlbumArtArea(current.data, layout);
    if (area != null) {
      final root = layout.root;
      Size limit(String w, String h, double fallback) => Size(
        (root.optInt(w) ?? fallback).toDouble(),
        (root.optInt(h) ?? fallback).toDouble(),
      );
      snapped =
          _fitToAlbumArt(
            window!,
            snapped,
            Size(
              layout.size.width - area.width,
              layout.size.height - area.height,
            ),
            min: limit("minimum_w", "minimum_h", 16),
            max: limit("maximum_w", "maximum_h", 8000),
          ) ??
          snapped;
    }
    if (window == SkinWindow.video) {
      snapped = _fitToVideo(layout, snapped) ?? snapped;
    }
    // Never larger than the display it is on: dragging a corner past the
    // screen's edge would leave a window nobody can reach the edges of.
    if (window != null) {
      final rect = dock.rectOf(window);
      final shown = rect == null
          ? null
          : DockGeometry.workAreaFor(rect, _workAreas());
      if (shown != null) {
        final scale = windowState.scaleOf(window);
        snapped = Size(
          min(snapped.width, (shown.width / scale).floorToDouble()),
          min(snapped.height, (shown.height / scale).floorToDouble()),
        );
      }
    }
    if (snapped == layout.size) return;
    current.resizeLayout(container, layout, snapped);
    _scriptsChanged();
    _scripts()
      ?..layoutResized(layout)
      ..layoutUserResized(layout)
      ..changed();
    _changed();
  }

  /// [size] (layout pixels), asked for by a drag on [window]'s resize
  /// handle, with its moving edges snapped to the screen and the windows
  /// next to it the way Wasabi's `resize.cpp` docks them, then kept within
  /// the layout's minimum and maximum size.
  Size _snapSize(
    ModernSkin current,
    SkinWindow window,
    WasabiLayout layout,
    Size size,
  ) {
    final scale = windowState.scaleOf(window);
    final snapped =
        dock.snapResize(
          window,
          size * scale,
          invertSnap: HardwareKeyboard.instance.isShiftPressed,
        ) /
        scale;
    return current.clampSize(layout, snapped);
  }

  /// Switches the modern container of [window] to its layout [name]; false
  /// when it has none of that name (the caller falls back to windowshade).
  bool switchLayout(SkinWindow window, String? name) {
    final skin = _current;
    final container = skin.modern?.container(window);
    final layout = name == null || container == null
        ? null
        : container.layout(name.trim());
    if (container == null || layout == null) return false;
    final before = skin.modern?.layout(window);
    if (identical(before, layout)) return true;
    skin.modern?.choose(container, layout);
    // The player's shade flag follows, for the menus that show it.
    final shadeLike = layout.id.toLowerCase().contains("shade");
    if (shadeLike != _isShaded(window)) _toggleShade(window);
    _scriptsChanged();
    _playerChanged();
    skinnedWindows.applyLayoutFlags(window);
    dock
        .nativeWindowOf(window)
        ?.setAlwaysOnTop(skinnedWindows.staysOnTop(window));
    if (before != null) {
      _scripts()?.layoutSwitched(container.id, before, layout);
    }
    _changed();
    return true;
  }

  /// Shades or unshades [window]. The shade toggle (a menu, a double click)
  /// overrides a layout a script chose.
  void toggleShade(SkinWindow window) {
    final skin = _current;
    final before = skin.modern?.layout(window);
    final container = skin.modern?.container(window);
    if (container != null) skin.modern?.unchoose(container);
    _toggleShade(window);
    // The skin's scripts hear of the layout it changed to.
    final after = skin.modern?.layout(window);
    if (before != null && after != null && !identical(before, after)) {
      skinnedWindows.applyLayoutFlags(window);
      dock
          .nativeWindowOf(window)
          ?.setAlwaysOnTop(skinnedWindows.staysOnTop(window));
    }
    if (before != null &&
        after != null &&
        container != null &&
        !identical(before, after)) {
      _scripts()?.layoutSwitched(container.id, before, after);
    }
  }

  /// A drag on the main window's resize grip: the main window scales so its
  /// bottom-right corner follows [corner] (relative to its top-left, in
  /// logical pixels), keeping the skin's proportions. The other windows
  /// keep their size; the ones docked to its edges move with them.
  void scaleMainTo(Offset corner) {
    final rect = dock.rectOf(SkinWindow.main);
    if (rect == null) return;
    final full =
        _current.modern?.layout(SkinWindow.main)?.size ??
        windowState.fullSize(SkinWindow.main);
    final area = DockGeometry.workAreaFor(rect, _workAreas());
    final limit = MainWindowScale.limitFor(full, area);
    setMainScale(
      MainWindowScale.fromCorner(
        windowState.baseSize(SkinWindow.main),
        corner,
        limit: limit,
      ),
    );
  }

  /// Gives the main window [scale], resizing it around its top-left corner.
  void setMainScale(double scale) {
    if (scale == windowState.mainScale) return;
    windowState.mainScale = scale;
    if (windowState.controllers.containsKey(SkinWindow.main)) {
      dock.resize(SkinWindow.main, windowState.scaled(SkinWindow.main));
      geometry.applyShapes();
    }
    _scheduleSave();
    _changed();
  }
}
