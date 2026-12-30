import "dart:math";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "paint_state.dart";

/// The picture of a drawing tool, as Photoshop draws it where the icon font
/// has nothing like it: an eraser, a lasso and dashed marquees, and arrows
/// that point up and to the left.
class ToolIcon extends StatelessWidget {
  const ToolIcon(this.tool, {this.size = 18, this.shadow = false, super.key});

  final PaintTool tool;
  final double size;

  /// Whether it has a shadow, to be seen over a picture.
  final bool shadow;

  @override
  Widget build(BuildContext context) => switch (tool) {
    PaintTool.eraser ||
    PaintTool.lasso ||
    PaintTool.select ||
    PaintTool.selectEllipse => CustomPaint(
      size: Size.square(size),
      painter: _ToolPainter(palette: context.amped, tool, shadow: shadow),
    ),
    _ => Transform.flip(
      // The arrows point up and to the left.
      flipX: tool.arranges,
      child: PlatformGlyph(
        switch (tool) {
          PaintTool.move => Icons.near_me,
          PaintTool.direct => Icons.near_me_outlined,
          PaintTool.pencil => Icons.edit,
          PaintTool.brush => Icons.brush_outlined,
          PaintTool.line => Icons.horizontal_rule,
          PaintTool.gradient => Icons.gradient,
          PaintTool.fill => Icons.format_color_fill,
          PaintTool.picker => Icons.colorize,
          PaintTool.wand => Icons.auto_fix_high,
          PaintTool.text => Icons.title,
          PaintTool.pen => Icons.draw_outlined,
          PaintTool.hotspot => Icons.my_location,
          _ => Icons.crop_square,
        },
        size: size,
        color: context.amped.text,
        shadows: shadow ? const [Shadow(blurRadius: 3)] : null,
      ),
    ),
  };
}

class _ToolPainter extends CustomPainter {
  const _ToolPainter(this.tool, {required this.palette, required this.shadow});

  final AmpedPalette palette;

  final PaintTool tool;
  final bool shadow;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 24 by 24 grid, as the icon font's are.
    canvas.scale(size.width / 24);
    if (shadow) {
      // A dark disc behind, to be seen over a light picture.
      canvas.drawCircle(
        const Offset(12, 12),
        13,
        Paint()..color = const Color(0x66000000),
      );
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = palette.text;
    switch (tool) {
      case PaintTool.eraser:
        // A slanted block, its rubbing end filled, over the line it clears.
        final block = Path()
          ..addPolygon(const [
            Offset(3, 15),
            Offset(13.5, 4.5),
            Offset(20.5, 11.5),
            Offset(12, 20),
            Offset(8, 20),
          ], true);
        final end = Path()
          ..addPolygon(const [
            Offset(3, 15),
            Offset(7.5, 10.5),
            Offset(14.5, 17.5),
            Offset(12, 20),
            Offset(8, 20),
          ], true);
        canvas
          ..drawPath(end, Paint()..color = palette.text)
          ..drawPath(block, line)
          ..drawLine(const Offset(12, 20), const Offset(21, 20), line);
      case PaintTool.lasso:
        final rope = Path()
          ..addOval(const Rect.fromLTWH(3, 3, 18, 12))
          ..moveTo(8, 14.5)
          ..cubicTo(3, 17, 9, 19, 6, 22);
        canvas
          ..drawPath(rope, line)
          ..drawCircle(const Offset(8, 15), 2, line);
      default:
        final shape = Path();
        const box = Rect.fromLTWH(3, 4, 18, 16);
        tool == PaintTool.selectEllipse
            ? shape.addOval(box)
            : shape.addRect(box);
        for (final metric in shape.computeMetrics()) {
          // A whole number of dashes, so that they meet evenly.
          final step = metric.length / max(1, (metric.length / 6.5).round());
          for (var at = 0.0; at < metric.length - 0.1; at += step) {
            canvas.drawPath(metric.extractPath(at, at + step * 0.55), line);
          }
        }
    }
  }

  @override
  bool shouldRepaint(_ToolPainter old) =>
      old.palette != palette || old.tool != tool || old.shadow != shadow;
}
