import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

/// A grip of light dots: two across and four down on a horizontal toolbar,
/// four across and two down on a vertical one.
class DotGridHandle extends StatelessWidget {
  const DotGridHandle({this.toolbar = Axis.horizontal, super.key});

  /// The way the toolbar it is on runs.
  final Axis toolbar;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: toolbar == Axis.horizontal ? const Size(8, 18) : const Size(18, 8),
    painter: _Dots(palette: context.amped, toolbar),
  );
}

class _Dots extends CustomPainter {
  const _Dots(this.toolbar, {required this.palette});

  final AmpedPalette palette;

  final Axis toolbar;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = palette.muted;
    for (var along = 0; along < 4; along++) {
      for (var across = 0; across < 2; across++) {
        final long = 2.0 + along * 14 / 3;
        final short = 2.0 + across * 4;
        canvas.drawCircle(
          toolbar == Axis.horizontal
              ? Offset(short, long)
              : Offset(long, short),
          1.25,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Dots old) =>
      old.palette != palette || old.toolbar != toolbar;
}
