import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "bitmap_document.dart";
import "layer_picks.dart";

/// A part of a picture on its map: where it is, what it is called, and
/// whether the player draws it over the bitmap rather than cutting it from it.
typedef MapPart = ({Rect area, String name, bool spot});

/// Paints a bitmap at a whole-number zoom, every pixel a sharp square, with
/// the grid and the sprites' outlines over it.
class BitmapPainter extends CustomPainter {
  const BitmapPainter({
    required this.document,
    required this.revision,
    required this.zoom,
    required this.grid,
    required this.parts,
    required this.outline,
    required this.spotOutline,
    this.columns = const [],
    this.rows = const [],
    this.onion = const [],
    this.onionRevision = 0,
    this.hotspot,
    this.seen,
  });

  /// What is seen at a pixel, where that is more than the picture itself.
  final int Function(int x, int y)? seen;

  /// Other pictures shown faintly under this one, each at its opacity: the
  /// frames around it.
  final List<(BitmapDocument, double)> onion;
  final int onionRevision;

  /// The pixel to mark as the pointer's position.
  final (int, int)? hotspot;

  final BitmapDocument document;
  final int revision;
  final int zoom;
  final bool grid;
  final List<MapPart> parts;
  final Color outline;
  final Color spotOutline;

  /// The guides, as pixel edges.
  final List<int> columns;
  final List<int> rows;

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
    for (final (under, opacity) in onion) {
      for (var y = 0; y < under.height && y < document.height; y++) {
        for (var x = 0; x < under.width && x < document.width; x++) {
          final color = Color(under.pixel(x, y));
          if (color.a == 0) continue;
          paint.color = color.withValues(alpha: color.a * opacity);
          canvas.drawRect(Rect.fromLTWH(x * z, y * z, z, z), paint);
        }
      }
    }
    // A run of one color in a row is one rectangle.
    final at = document.maskView == MaskView.mask
        ? document.shown
        : seen ?? document.shown;
    for (var y = 0; y < document.height; y++) {
      var x = 0;
      while (x < document.width) {
        final color = at(x, y);
        var end = x + 1;
        while (end < document.width && at(end, y) == color) {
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
    _map(canvas, z);
    final guide = Paint()
      ..color = const Color(0xFF00E5FF)
      ..strokeWidth = 1;
    for (final x in columns) {
      canvas.drawLine(Offset(x * z, 0), Offset(x * z, size.height), guide);
    }
    for (final y in rows) {
      canvas.drawLine(Offset(0, y * z), Offset(size.width, y * z), guide);
    }
    final spot = hotspot;
    if (spot != null) {
      final center = Offset((spot.$1 + 0.5) * z, (spot.$2 + 0.5) * z);
      for (final (color, width) in [(Colors.white, 4.0), (Colors.red, 2.0)]) {
        final mark = Paint()
          ..color = color
          ..strokeWidth = width;
        canvas
          ..drawLine(center - Offset(z, 0), center + Offset(z, 0), mark)
          ..drawLine(center - Offset(0, z), center + Offset(0, z), mark);
      }
    }
  }

  // The parts' boxes, then their names, the small ones over the large.
  void _map(Canvas canvas, double z) {
    final boxes = [
      for (final part in parts)
        (
          part,
          Rect.fromLTRB(
            part.area.left * z,
            part.area.top * z,
            part.area.right * z,
            part.area.bottom * z,
          ),
        ),
    ]..sort((a, b) => _size(b.$2).compareTo(_size(a.$2)));
    for (final (part, box) in boxes) {
      canvas.drawRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = (part.spot ? spotOutline : outline).withValues(alpha: 0.8),
      );
    }
    for (final (part, box) in boxes) {
      // A box too small to read a name in has none; the bar under the picture
      // names it.
      if (part.name.isEmpty || box.width < 24 || box.height < 12) continue;
      final text = TextPainter(
        text: TextSpan(
          text: part.name,
          style: const TextStyle(fontSize: 9, color: Colors.white),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: "…",
      )..layout(maxWidth: box.width - 4);
      final at = box.topLeft + const Offset(2, 1);
      canvas.drawRect(
        (at & text.size).inflate(1),
        Paint()..color = const Color(0x99000000),
      );
      text
        ..paint(canvas, at)
        ..dispose();
    }
  }

  static double _size(Rect rect) => rect.width * rect.height;

  @override
  bool shouldRepaint(BitmapPainter old) =>
      old.document != document ||
      old.revision != revision ||
      old.zoom != zoom ||
      old.grid != grid ||
      !listEquals(old.parts, parts) ||
      !listEquals(old.columns, columns) ||
      !listEquals(old.rows, rows) ||
      old.spotOutline != spotOutline ||
      !listEquals(old.onion, onion) ||
      old.onionRevision != onionRevision ||
      old.hotspot != hotspot ||
      old.seen != seen ||
      old.outline != outline;
}
