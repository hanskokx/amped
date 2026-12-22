import "package:amped_skin_project/amped_skin_project.dart";
import "package:material_ui/material_ui.dart";

import "bitmap_document.dart";

/// Paints a bitmap at a whole-number zoom, every pixel a sharp square, with
/// the grid, the sprites' outlines and the selection over it.
class BitmapPainter extends CustomPainter {
  const BitmapPainter({
    required this.document,
    required this.revision,
    required this.zoom,
    required this.grid,
    required this.sprites,
    required this.selection,
    required this.outline,
  });

  final BitmapDocument document;
  final int revision;
  final int zoom;
  final bool grid;
  final List<ClassicSprite> sprites;
  final PixelRect? selection;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final z = zoom.toDouble();
    final paint = Paint()..isAntiAlias = false;
    // Behind a transparent pixel there is a checkerboard.
    if (document.isPng) {
      final light = Paint()..color = const Color(0xFFCCCCCC);
      canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
      for (var y = 0; y * 8 < size.height; y++) {
        for (var x = y % 2; x * 8 < size.width; x += 2) {
          canvas.drawRect(Rect.fromLTWH(x * 8, y * 8, 8, 8), light);
        }
      }
    }
    // A run of one color in a row is one rectangle.
    for (var y = 0; y < document.height; y++) {
      var x = 0;
      while (x < document.width) {
        final color = document.pixel(x, y);
        var end = x + 1;
        while (end < document.width && document.pixel(end, y) == color) {
          end++;
        }
        paint.color = Color(color);
        canvas.drawRect(Rect.fromLTWH(x * z, y * z, (end - x) * z, z), paint);
        x = end;
      }
    }
    if (grid) {
      final line = Paint()..color = outline.withValues(alpha: 0.25);
      for (var x = 0; x <= document.width; x++) {
        canvas.drawLine(Offset(x * z, 0), Offset(x * z, size.height), line);
      }
      for (var y = 0; y <= document.height; y++) {
        canvas.drawLine(Offset(0, y * z), Offset(size.width, y * z), line);
      }
    }
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..color = outline.withValues(alpha: 0.5);
    for (final s in sprites) {
      canvas.drawRect(Rect.fromLTWH(s.x * z, s.y * z, s.w * z, s.h * z), edge);
    }
    final picked = selection;
    if (picked != null) {
      canvas.drawRect(
        Rect.fromLTWH(
          picked.left * z,
          picked.top * z,
          picked.width * z,
          picked.height * z,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = outline,
      );
    }
  }

  @override
  bool shouldRepaint(BitmapPainter old) =>
      old.document != document ||
      old.revision != revision ||
      old.zoom != zoom ||
      old.grid != grid ||
      old.sprites.length != sprites.length ||
      old.selection != selection ||
      old.outline != outline;
}
