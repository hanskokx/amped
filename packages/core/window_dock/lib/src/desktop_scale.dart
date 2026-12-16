import "dart:io";
import "dart:ui";

import "package:flutter/rendering.dart";
import "package:flutter/widgets.dart";

import "native/linux_bindings.dart" as gtk;

/// The part of the desktop's scale that the platform leaves to the app.
///
/// GTK 3 only scales windows by whole numbers. At a fractional desktop scale,
/// such as KDE's 150% on XWayland, it reports the rest as a font resolution
/// and the engine draws at 100%. Amped applies [factor] itself, as if it were
/// part of the engine's pixel ratio: [DesktopScaledBinding] for drawing and
/// the pointer, [DesktopScaledMedia] for what widgets are told, and
/// `NativeWindow` and `NativeScreen` for window and screen coordinates. All
/// other code works in logical pixels that already include it.
abstract final class DesktopScale {
  /// How many GTK pixels one of the app's logical pixels covers; 1 except on
  /// Linux. Read once, when first needed (after GTK has started).
  static final double factor = Platform.isLinux ? _fromGtk() : 1;

  static double _fromGtk() {
    try {
      return fromDpi(gtk.screenResolution());
    } on Object {
      // A process without GTK, such as the test runner.
      return 1;
    }
  }

  /// The factor for a screen resolution of [dpi], where 96 is unscaled: to
  /// the nearest quarter, which desktops scale in, and never below 1. GTK
  /// reports -1 for a resolution that is not set.
  static double fromDpi(double dpi) {
    if (!dpi.isFinite || dpi <= 96) return 1;
    return ((dpi / 96 * 4).round() / 4).clamp(1, 4).toDouble();
  }

  /// The whole pixel for [position], in pixels. A half always goes up, and so
  /// does what arithmetic left just short of one: windows docked edge to edge
  /// often land on halves, and must round the same way to stay touching.
  static int pixel(double position) => (position + 0.5 + 1e-6).floor();

  /// [rect] with every side multiplied by [by].
  static Rect scaleRect(Rect rect, double by) => Rect.fromLTRB(
    rect.left * by,
    rect.top * by,
    rect.right * by,
    rect.bottom * by,
  );

  /// How a view with the engine's pixel ratio is drawn at [scale] on top.
  static ViewConfiguration viewConfiguration(FlutterView view, double scale) {
    final physical = ViewConfiguration.fromView(view).physicalConstraints;
    final ratio = view.devicePixelRatio * scale;
    return ViewConfiguration(
      physicalConstraints: physical,
      logicalConstraints: physical / ratio,
      devicePixelRatio: ratio,
    );
  }

  /// [packet] with its positions and distances divided by [scale]. The
  /// framework then divides them by the engine's pixel ratio, which leaves
  /// them in the app's logical pixels.
  static PointerDataPacket scalePointers(
    PointerDataPacket packet,
    double scale,
  ) => PointerDataPacket(
    data: [
      for (final data in packet.data)
        PointerData(
          viewId: data.viewId,
          embedderId: data.embedderId,
          timeStamp: data.timeStamp,
          change: data.change,
          kind: data.kind,
          signalKind: data.signalKind,
          device: data.device,
          pointerIdentifier: data.pointerIdentifier,
          physicalX: data.physicalX / scale,
          physicalY: data.physicalY / scale,
          physicalDeltaX: data.physicalDeltaX / scale,
          physicalDeltaY: data.physicalDeltaY / scale,
          buttons: data.buttons,
          obscured: data.obscured,
          synthesized: data.synthesized,
          pressure: data.pressure,
          pressureMin: data.pressureMin,
          pressureMax: data.pressureMax,
          distance: data.distance,
          distanceMax: data.distanceMax,
          size: data.size,
          radiusMajor: data.radiusMajor / scale,
          radiusMinor: data.radiusMinor / scale,
          radiusMin: data.radiusMin / scale,
          radiusMax: data.radiusMax / scale,
          orientation: data.orientation,
          tilt: data.tilt,
          platformData: data.platformData,
          scrollDeltaX: data.scrollDeltaX / scale,
          scrollDeltaY: data.scrollDeltaY / scale,
          panX: data.panX / scale,
          panY: data.panY / scale,
          panDeltaX: data.panDeltaX / scale,
          panDeltaY: data.panDeltaY / scale,
          scale: data.scale,
          rotation: data.rotation,
          onRespond: ({allowPlatformDefault = false}) =>
              data.respond(allowPlatformDefault: allowPlatformDefault),
        ),
    ],
  );
}

/// The widgets binding that draws every view, and reads its pointer, at
/// [DesktopScale.factor].
class DesktopScaledBinding extends WidgetsFlutterBinding {
  DesktopScaledBinding._();

  /// `WidgetsFlutterBinding.ensureInitialized`, with this binding where the
  /// desktop leaves a scale to the app. Call it before anything else creates
  /// a binding.
  static void ensureInitialized() {
    if (DesktopScale.factor == 1) {
      WidgetsFlutterBinding.ensureInitialized();
    } else {
      DesktopScaledBinding._();
    }
  }

  @override
  void initInstances() {
    super.initInstances();
    final handle = platformDispatcher.onPointerDataPacket;
    platformDispatcher.onPointerDataPacket = (packet) => handle?.call(
      DesktopScale.scalePointers(packet, DesktopScale.factor),
    );
  }

  @override
  ViewConfiguration createViewConfigurationFor(RenderView renderView) =>
      DesktopScale.viewConfiguration(
        renderView.flutterView,
        DesktopScale.factor,
      );
}

/// Tells the widgets in a window its size and pixel ratio as
/// [DesktopScaledBinding] draws it. Place directly inside the window's view.
class DesktopScaledMedia extends StatelessWidget {
  const DesktopScaledMedia({required this.child, this.scale, super.key});

  final Widget child;

  /// [DesktopScale.factor], unless given.
  final double? scale;

  @override
  Widget build(BuildContext context) {
    final scale = this.scale ?? DesktopScale.factor;
    final data = MediaQuery.of(context);
    return MediaQuery(
      data: data.copyWith(
        size: data.size / scale,
        devicePixelRatio: data.devicePixelRatio * scale,
        padding: data.padding / scale,
        viewPadding: data.viewPadding / scale,
        viewInsets: data.viewInsets / scale,
      ),
      child: child,
    );
  }
}
