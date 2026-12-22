import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

/// A grip of light dots, two across and four down. A toolbar that stands
/// upright turns it.
class DotGridHandle extends StatelessWidget {
  const DotGridHandle({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size(8, 18), painter: _Dots());
}

class _Dots extends CustomPainter {
  const _Dots();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AmpedColors.muted;
    for (var row = 0; row < 4; row++) {
      for (var column = 0; column < 2; column++) {
        canvas.drawCircle(
          Offset(2.0 + column * 4, 2.0 + row * 14 / 3),
          1.25,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Dots old) => false;
}
