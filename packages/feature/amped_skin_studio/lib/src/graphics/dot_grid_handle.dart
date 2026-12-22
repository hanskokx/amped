import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

/// A grip of light dots, two across and four down, or the other way about
/// along [axis] horizontal.
class DotGridHandle extends StatelessWidget {
  const DotGridHandle({this.axis = Axis.vertical, super.key});

  final Axis axis;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: axis == Axis.vertical ? const Size(8, 18) : const Size(18, 8),
    painter: _Dots(axis),
  );
}

class _Dots extends CustomPainter {
  const _Dots(this.axis);

  final Axis axis;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AmpedColors.muted;
    for (var along = 0; along < 4; along++) {
      for (var across = 0; across < 2; across++) {
        final long = 2.0 + along * 14 / 3;
        final short = 2.0 + across * 4;
        canvas.drawCircle(
          axis == Axis.vertical ? Offset(short, long) : Offset(long, short),
          1.25,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.axis != axis;
}
