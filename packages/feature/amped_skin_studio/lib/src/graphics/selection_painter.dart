import "package:flutter/foundation.dart";
import "package:flutter/rendering.dart";

import "selection.dart";

/// The edge of the selection as marching ants, and the line of a lasso while
/// it is drawn.
class SelectionPainter extends CustomPainter {
  SelectionPainter({
    required this.selection,
    required this.handles,
    required this.lasso,
    required this.zoom,
    required this.step,
  }) : super(repaint: step);

  final PixelSelection? selection;
  final List<(int, int)> lasso;

  /// The points of the art picked that can be dragged.
  final List<Offset> handles;
  final int zoom;

  /// How far the ants have walked.
  final ValueNotifier<int> step;

  static const double _dash = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final z = zoom.toDouble();
    final path = Path();
    final picked = selection;
    final bounds = picked?.bounds;
    if (picked != null && bounds != null) {
      // Runs along each row and column edge, where one side is picked and the
      // other is not.
      for (var y = bounds.top; y <= bounds.top + bounds.height; y++) {
        for (var x = bounds.left; x < bounds.left + bounds.width; x++) {
          if (picked.contains(x, y) != picked.contains(x, y - 1)) {
            path
              ..moveTo(x * z, y * z)
              ..lineTo((x + 1) * z, y * z);
          }
        }
      }
      for (var x = bounds.left; x <= bounds.left + bounds.width; x++) {
        for (var y = bounds.top; y < bounds.top + bounds.height; y++) {
          if (picked.contains(x, y) != picked.contains(x - 1, y)) {
            path
              ..moveTo(x * z, y * z)
              ..lineTo(x * z, (y + 1) * z);
          }
        }
      }
    }
    for (final (i, (x, y)) in lasso.indexed) {
      final at = Offset((x + 0.5) * z, (y + 0.5) * z);
      i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    final dark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFF000000);
    canvas.drawPath(path, dark);
    final light = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFFFFFFF);
    for (final metric in path.computeMetrics()) {
      for (
        var at = (step.value % 8) - 8.0;
        at < metric.length;
        at += _dash * 2
      ) {
        canvas.drawPath(metric.extractPath(at, at + _dash), light);
      }
    }
    for (final handle in handles) {
      final knob = Rect.fromCenter(center: handle * z, width: 8, height: 8);
      canvas
        ..drawRect(knob, Paint()..color = const Color(0xFFFFFFFF))
        ..drawRect(knob, dark);
    }
  }

  @override
  bool shouldRepaint(SelectionPainter old) =>
      old.selection != selection ||
      old.lasso.length != lasso.length ||
      old.zoom != zoom ||
      !listEquals(old.handles, handles);
}
