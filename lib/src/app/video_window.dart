import "dart:math";
import "dart:ui";

import "package:amped_classic_skin/amped_classic_skin.dart"
    show videoWindowInsets;
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart" show visibleForTesting;
import "package:window_dock/window_dock.dart";

import "../common/amped_dialog.dart";
import "../player/player_state.dart";
import "dialog_manager.dart";
import "window_state.dart";

/// The window that shows the video: its size when the picture changes, the
/// 1x and 2x buttons, and the fullscreen picture over everything.
class VideoWindow {
  VideoWindow({
    required this.player,
    required this.dialogs,
    required this.windowState,
    required this.dock,
    required this._skin,
    required this._scripts,
    required this._hiddenToTray,
    required this._isOpen,
    required this._create,
    required this._resize,
    required this._resizeModern,
    NativeWindow Function(AppWindowController)? nativeOf,
  }) : _nativeOf = nativeOf ?? NativeWindow.of;

  /// How a native window is reached: the real one unless a test gives its
  /// own.
  final NativeWindow Function(AppWindowController) _nativeOf;

  final PlayerState player;
  final DialogManager dialogs;
  final WindowState windowState;
  final DockManager<SkinWindow> dock;
  final Skin Function() _skin;
  final WasabiScriptRuntime? Function() _scripts;
  final bool Function() _hiddenToTray;
  final bool Function(SkinWindow window) _isOpen;
  final void Function(SkinWindow window) _create;
  final void Function(SkinWindow window, Size size) _resize;
  final void Function(String containerId, WasabiLayout layout, Size size)
  _resizeModern;

  /// The classic Video window's 1x and 2x buttons (`ID_VIDEOWND_ZOOM100`,
  /// `ZOOM200`): sizes the window so the picture shows at [zoom] times its
  /// own size, at least 256×64 (`UpdateVideoSize`).
  void zoom(double zoom) {
    final picture = player.video?.videoSize ?? const Size(320, 240);
    const frame = videoWindowInsets;
    _resize(
      SkinWindow.video,
      Size(
        max(picture.width * zoom, 256) + frame.horizontal,
        max(picture.height * zoom, 64) + frame.vertical,
      ),
    );
  }

  /// A modern skin's 1x and 2x video buttons (`VID_1X`, `VID_2X`): sizes
  /// the window showing the video so the picture is [zoom] times its own
  /// size.
  void zoomModern(double zoom) {
    final scripts = _scripts();
    final picture = player.video?.videoSize;
    final skin = _skin();
    if (skin is! ModernSkin || scripts == null || picture == null) return;
    for (final window in SkinWindow.values) {
      final container = skin.modern?.container(window);
      final layout = skin.modern?.layout(window);
      if (container == null || layout == null || !_isOpen(window)) continue;
      final area = videoArea(scripts, layout.root);
      if (area == null) continue;
      _resizeModern(
        container.id,
        layout,
        Size(
          layout.size.width + picture.width * zoom - area.width,
          layout.size.height + picture.height * zoom - area.height,
        ),
      );
      return;
    }
  }

  /// The size of the visible video component in [node], or null.
  @visibleForTesting
  static Size? videoArea(WasabiScriptRuntime scripts, WasabiObject node) {
    for (final child in node.children) {
      if (!child.visible) continue;
      if (wasabiComponentName(child) == "video") {
        return scripts.rectOf(child).size;
      }
      final inside = videoArea(scripts, child);
      if (inside != null) return inside;
    }
    return null;
  }

  /// Fills the screen with the playing video, or brings it back
  /// (`VID_FS`, a double-click on the picture).
  void toggleFullscreen() {
    final controller = dialogs.windows[AmpedDialog.video];
    if (controller != null) {
      _nativeOf(controller).setFullscreen(false);
      dialogs.close(AmpedDialog.video);
      sync();
      return;
    }
    if (!player.videoPlaying) return;
    dialogs.open(AmpedDialog.video);
    final opened = dialogs.windows[AmpedDialog.video];
    if (opened == null) return;
    _nativeOf(opened)
      ..configure()
      ..setFullscreen(true)
      ..focus();
    sync();
  }

  /// Gives the classic Video window the playing picture's shape, keeping
  /// its width: when the video changes, and when the window opens.
  void fit() {
    if (!windowState.controllers.containsKey(SkinWindow.video) ||
        player.video?.videoSize == null) {
      return;
    }
    final skin = _skin();
    if (skin.hasModernLook(SkinWindow.video)) {
      final container = skin.modern?.container(SkinWindow.video);
      final layout = skin.modern?.layout(SkinWindow.video);
      if (container != null &&
          layout != null &&
          fitToModernVideo(layout, layout.size) != layout.size) {
        _resizeModern(container.id, layout, layout.size);
      }
      return;
    }
    _resize(SkinWindow.video, windowState.fullSize(SkinWindow.video));
  }

  /// [size] for a modern skin's Video window layout with its video
  /// component in the playing picture's shape, taking the width of [size];
  /// null without a picture or a visible video component.
  Size? fitToModernVideo(WasabiLayout layout, Size size) =>
      fitModernLayout(layout, size, player.video?.videoSize, _scripts());

  /// [fitToModernVideo] for a [picture] and the skin's [scripts].
  @visibleForTesting
  static Size? fitModernLayout(
    WasabiLayout layout,
    Size size,
    Size? picture,
    WasabiScriptRuntime? scripts,
  ) {
    if (picture == null || scripts == null) return null;
    if (picture.width <= 0 || picture.height <= 0) return null;
    final area = videoArea(scripts, layout.root);
    if (area == null || area.isEmpty) return null;
    final frame = Size(
      layout.size.width - area.width,
      layout.size.height - area.height,
    );
    final width = size.width - frame.width;
    if (width < 1) return null;
    final root = layout.root;
    double limit(String name, double fallback) =>
        (root.optInt(name) ?? fallback).toDouble();
    return Size(
      size.width.clamp(limit("minimum_w", 16), limit("maximum_w", 8000)),
      (frame.height + width * picture.height / picture.width)
          .roundToDouble()
          .clamp(limit("minimum_h", 16), limit("maximum_h", 8000)),
    );
  }

  /// [size] for the Video [window] with the playing [picture]'s shape,
  /// taking the width of [size]; null for other windows or without a picture.
  static Size? fitToPicture(SkinWindow window, Size size, Size? picture) {
    if (window != SkinWindow.video || picture == null) return null;
    if (picture.width <= 0 || picture.height <= 0) return null;
    const frame = videoWindowInsets;
    final width = size.width.round().toDouble().clamp(window.minWidth, 8000.0);
    final height =
        ((width - frame.horizontal) * picture.height / picture.width +
                frame.vertical)
            .round()
            .toDouble();
    return Size(
      width,
      height.clamp(SkinWindow.minResizableSize.height, 8000.0),
    );
  }

  /// The classic Video window shows while it is open, except under the
  /// fullscreen video, which it must not float over.
  bool get shows =>
      !_hiddenToTray() &&
      _isOpen(SkinWindow.video) &&
      !dialogs.windows.containsKey(AmpedDialog.video);

  /// Shows or hides the Video window to match [shows], making it first.
  void sync() {
    final show = shows;
    if (!windowState.controllers.containsKey(SkinWindow.video)) {
      if (show) _create(SkinWindow.video);
      return;
    }
    if (dock.isVisible(SkinWindow.video) != show) {
      dock.setVisible(SkinWindow.video, show);
    }
  }
}
