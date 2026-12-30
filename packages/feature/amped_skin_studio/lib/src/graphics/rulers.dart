import "dart:math";

import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

/// How thick a ruler is.
const double rulerSize = 18;

/// A ruler along one side of the picture, marked in the picture's pixels.
/// Dragging from it makes a guide.
class Ruler extends StatelessWidget {
  const Ruler({
    required this.axis,
    required this.zoom,
    required this.origin,
    required this.scroll,
    required this.label,
    required this.onDrag,
    required this.onDrop,
    super.key,
  });

  /// The way it runs.
  final Axis axis;
  final int zoom;

  /// Where the picture's first pixel is along the ruler before scrolling.
  final double origin;

  /// The scrolling along [axis].
  final ScrollController scroll;

  /// What a screen reader calls it.
  final String label;

  /// Told where the pointer is, on the screen, while it is dragged and when it
  /// lets go.
  final ValueChanged<Offset> onDrag;
  final ValueChanged<Offset> onDrop;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: MouseRegion(
      cursor: axis == Axis.horizontal
          ? SystemMouseCursors.resizeUpDown
          : SystemMouseCursors.resizeLeftRight,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => onDrag(event.position),
        onPointerMove: (event) => onDrag(event.position),
        onPointerUp: (event) => onDrop(event.position),
        child: ClipRect(
          child: CustomPaint(
            size: axis == Axis.horizontal
                ? const Size(double.infinity, rulerSize)
                : const Size(rulerSize, double.infinity),
            painter: _RulerPainter(
              palette: context.amped,
              axis: axis,
              zoom: zoom,
              origin: origin,
              scroll: scroll,
            ),
          ),
        ),
      ),
    ),
  );
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({
    required this.palette,
    required this.axis,
    required this.zoom,
    required this.origin,
    required this.scroll,
  }) : super(repaint: scroll);

  final AmpedPalette palette;

  final Axis axis;
  final int zoom;
  final double origin;
  final ScrollController scroll;

  @override
  void paint(Canvas canvas, Size size) {
    final across = axis == Axis.horizontal;
    final length = across ? size.width : size.height;
    final start = origin - (scroll.hasClients ? scroll.offset : 0);
    // Numbers far enough apart to be read.
    final step = const [1, 2, 5, 10, 20, 50, 100, 200, 500].firstWhere(
      (step) => step * zoom >= 36,
      orElse: () => 1000,
    );
    final minor = zoom >= 4 ? 1 : max(1, step ~/ 5);
    final line = Paint()..color = palette.muted;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = palette.overlayLine,
    );
    for (
      var p = (-start / zoom / minor).floor() * minor;
      start + p * zoom <= length;
      p += minor
    ) {
      final at = (start + p * zoom).roundToDouble() + 0.5;
      final numbered = p % step == 0;
      final long = numbered ? rulerSize : (p % max(minor, 5) == 0 ? 6.0 : 3.0);
      canvas.drawLine(
        across ? Offset(at, rulerSize - long) : Offset(rulerSize - long, at),
        across ? Offset(at, rulerSize) : Offset(rulerSize, at),
        line,
      );
      if (!numbered) continue;
      final text = TextPainter(
        text: TextSpan(
          text: "$p",
          // The muted color is too faint for numbers this small.
          style: AmpedText.rem(0.6, color: palette.text),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      if (across) {
        canvas.translate(at + 2, 0);
      } else {
        canvas
          ..translate(0, at + 2 + text.width)
          ..rotate(-pi / 2);
      }
      text.paint(canvas, Offset.zero);
      canvas.restore();
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.palette != palette ||
      old.axis != axis ||
      old.zoom != zoom ||
      old.origin != origin ||
      old.scroll != scroll;
}
