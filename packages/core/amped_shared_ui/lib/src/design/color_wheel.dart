import "dart:math";

import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

/// Hue around and saturation out from the middle, as bright as the color's
/// value. The arrow keys turn the hue and change the saturation.
class ColorWheel extends StatelessWidget {
  const ColorWheel({
    required this.color,
    required this.onChanged,
    required this.label,
    this.litAtBlack = false,
    super.key,
  });

  final HSVColor color;
  final ValueChanged<HSVColor> onChanged;
  final String label;

  /// Whether black is shown as the wheel at full brightness, for a picker where
  /// choosing on it then gives a color.
  final bool litAtBlack;

  void _at(Offset position, double size) {
    final from = position - Offset(size / 2, size / 2);
    onChanged(
      color
          .withHue((atan2(from.dy, from.dx) * 180 / pi + 360) % 360)
          .withSaturation(min(1, from.distance / (size / 2))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = min(
            180.0,
            min(constraints.maxWidth, constraints.maxHeight),
          );
          return Focus(
            onKeyEvent: (node, event) {
              if (event is KeyUpEvent) return KeyEventResult.ignored;
              final (hue, saturation) = switch (event.logicalKey) {
                LogicalKeyboardKey.arrowLeft => (-5.0, 0.0),
                LogicalKeyboardKey.arrowRight => (5.0, 0.0),
                LogicalKeyboardKey.arrowUp => (0.0, 0.05),
                LogicalKeyboardKey.arrowDown => (0.0, -0.05),
                _ => (0.0, 0.0),
              };
              if (hue == 0 && saturation == 0) return KeyEventResult.ignored;
              onChanged(
                color
                    .withHue((color.hue + hue + 360) % 360)
                    .withSaturation(
                      (color.saturation + saturation).clamp(0, 1),
                    ),
              );
              return KeyEventResult.handled;
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.precise,
              child: GestureDetector(
                onTapDown: (d) => _at(d.localPosition, size),
                onPanUpdate: (d) => _at(d.localPosition, size),
                child: CustomPaint(
                  size: Size.square(size),
                  painter: _WheelPainter(
                    color,
                    light: litAtBlack && color.value == 0 ? 1 : color.value,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  const _WheelPainter(this.color, {required this.light});

  final HSVColor color;

  /// How bright the wheel itself is drawn.
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final circle = Rect.fromCircle(center: center, radius: radius);
    // The brightness goes into the colors themselves: black laid over them
    // would leave their soft edges showing as a bright rim.
    final middle = HSVColor.fromAHSV(1, 0, 0, light).toColor();
    canvas
      ..drawCircle(
        center,
        radius,
        Paint()
          ..shader = SweepGradient(
            colors: [
              for (var hue = 0; hue <= 360; hue += 60)
                HSVColor.fromAHSV(1, hue % 360, 1, light).toColor(),
            ],
          ).createShader(circle),
      )
      ..drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [middle, middle.withValues(alpha: 0)],
          ).createShader(circle),
      );
    final angle = color.hue * pi / 180;
    final at =
        center + Offset(cos(angle), sin(angle)) * (color.saturation * radius);
    for (final (stroke, ring) in [
      (3.0, const Color(0xFF000000)),
      (1.5, const Color(0xFFFFFFFF)),
    ]) {
      canvas.drawCircle(
        at,
        6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = ring,
      );
    }
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.color != color || old.light != light;
}
