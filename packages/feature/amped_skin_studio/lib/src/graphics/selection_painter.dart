import "package:flutter/foundation.dart";
import "package:flutter/rendering.dart";

import "selection.dart";
import "vector_path.dart";

/// The edge of the selection as marching ants, and the line of a lasso while
/// it is drawn.
class SelectionPainter extends CustomPainter {
  SelectionPainter({
    required this.selection,
    required this.handles,
    required this.lasso,
    required this.zoom,
    required this.step,
    this.box = const [],
    this.knob,
    this.pen,
    this.closing,
    this.bounds,
  }) : super(repaint: step);

  /// Around what is on the layer or group picked, in the picture's pixels.
  final Rect? bounds;

  /// The point a click would close the path at.
  final Offset? closing;

  /// The path shown for the pen to work.
  final VectorPath? pen;

  /// The corners of the picked shape's bounding box, in the picture's pixels.
  final List<Offset> box;

  /// Where its turning handle is, on the canvas.
  final Offset? knob;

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
    if (picked != null) {
      for (final loop in selectionOutlines(picked)) {
        path.addPolygon([for (final corner in loop) corner * z], true);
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
    if (bounds case final bounds?) {
      final edge = Rect.fromLTRB(
        bounds.left * z,
        bounds.top * z,
        bounds.right * z,
        bounds.bottom * z,
      );
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFF4DA3FF);
      canvas.drawRect(edge, line);
      for (final corner in [
        edge.topLeft,
        edge.topRight,
        edge.bottomLeft,
        edge.bottomRight,
      ]) {
        final handle = Rect.fromCircle(center: corner, radius: 3);
        canvas
          ..drawRect(handle, Paint()..color = const Color(0xFFFFFFFF))
          ..drawRect(handle, line);
      }
    }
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
    if (box.isNotEmpty) {
      final outline = Path()
        ..addPolygon([for (final corner in box) corner * z], true);
      canvas
        ..drawPath(outline, dark)
        ..drawPath(outline, light..strokeWidth = 1);
    }
    if (this.knob case final at?) {
      final top = (box[0] + box[1]) / 2 * z;
      canvas
        ..drawLine(top, at, dark)
        ..drawCircle(at, 4.5, Paint()..color = const Color(0xFFFFFFFF))
        ..drawCircle(at, 4.5, dark);
    }
    if (pen case final pen?) _paintPath(canvas, pen, z, dark);
    for (final handle in handles) {
      final knob = Rect.fromCenter(center: handle * z, width: 8, height: 8);
      canvas
        ..drawRect(knob, Paint()..color = const Color(0xFFFFFFFF))
        ..drawRect(knob, dark);
    }
  }

  // The lines of [pen], its points as squares and their handles as dots.
  void _paintPath(Canvas canvas, VectorPath pen, double z, Paint dark) {
    final line = Path();
    for (final sub in pen.subpaths) {
      line.addPolygon(
        [for (final at in sub.flattened()) at * z],
        false,
      );
    }
    final blue = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFF2D8CFF);
    // Edged in white, so that it shows on a picture of its own color too.
    canvas
      ..drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xCCFFFFFF),
      )
      ..drawPath(line, blue);
    final white = Paint()..color = const Color(0xFFFFFFFF);
    for (final sub in pen.subpaths) {
      for (final (i, point) in sub.points.indexed) {
        for (final handle in [?point.into, ?point.out]) {
          canvas
            ..drawLine(point.at * z, handle * z, blue)
            ..drawCircle(handle * z, 3, white)
            ..drawCircle(handle * z, 3, blue);
        }
        // The ends of a run left open are round, the points between square.
        if (!sub.closed && (i == 0 || i == sub.points.length - 1)) {
          canvas
            ..drawCircle(point.at * z, 4, white)
            ..drawCircle(point.at * z, 4, dark);
          continue;
        }
        final knob = Rect.fromCenter(
          center: point.at * z,
          width: 7,
          height: 7,
        );
        canvas
          ..drawRect(knob, white)
          ..drawRect(knob, dark);
      }
    }
    if (closing case final closing?) {
      canvas
        ..drawCircle(closing * z, 8, blue..strokeWidth = 2)
        ..drawCircle(closing * z, 4, Paint()..color = blue.color);
    }
  }

  @override
  bool shouldRepaint(SelectionPainter old) =>
      !identical(old.pen, pen) ||
      old.closing != closing ||
      old.bounds != bounds ||
      old.selection != selection ||
      old.lasso.length != lasso.length ||
      old.zoom != zoom ||
      !listEquals(old.handles, handles) ||
      !listEquals(old.box, box) ||
      old.knob != knob;
}

/// The closed outlines around what [selection] picks, corner to corner in the
/// picture's pixels, so that dashes can walk each one all the way round.
List<List<Offset>> selectionOutlines(PixelSelection selection) {
  final bounds = selection.bounds;
  if (bounds == null) return const [];
  // Each edge between a picked pixel and one that is not, going clockwise
  // around the picked one, by the corner it leaves.
  final edges = <(int, int), List<(int, int)>>{};
  void edge(int x1, int y1, int x2, int y2) =>
      (edges[(x1, y1)] ??= []).add((x2, y2));
  for (var y = bounds.top; y < bounds.top + bounds.height; y++) {
    for (var x = bounds.left; x < bounds.left + bounds.width; x++) {
      if (!selection.contains(x, y)) continue;
      if (!selection.contains(x, y - 1)) edge(x, y, x + 1, y);
      if (!selection.contains(x + 1, y)) edge(x + 1, y, x + 1, y + 1);
      if (!selection.contains(x, y + 1)) edge(x + 1, y + 1, x, y + 1);
      if (!selection.contains(x - 1, y)) edge(x, y + 1, x, y);
    }
  }
  final loops = <List<Offset>>[];
  while (edges.isNotEmpty) {
    final start = edges.keys.first;
    var at = start;
    final corners = <(int, int)>[];
    do {
      final from = edges[at]!;
      final next = from.removeLast();
      if (from.isEmpty) edges.remove(at);
      corners.add(at);
      at = next;
    } while (at != start);
    // Only where it turns is a corner.
    loops.add([
      for (final (i, (x, y)) in corners.indexed)
        if (() {
          final (px, py) = corners[(i - 1 + corners.length) % corners.length];
          final (nx, ny) = corners[(i + 1) % corners.length];
          return (x - px) != (nx - x) || (y - py) != (ny - y);
        }())
          Offset(x.toDouble(), y.toDouble()),
    ]);
  }
  return loops;
}
