import "dart:async";

import "package:amped_cursor/amped_cursor.dart";
import "package:material_ui/material_ui.dart";

import "bitmap_document.dart";

/// Paints a picture to fill its box, each pixel a square.
class PicturePainter extends CustomPainter {
  PicturePainter(this.picture) : revision = picture.revision;

  final BitmapDocument picture;
  final int revision;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / picture.width;
    final h = size.height / picture.height;
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < picture.height; y++) {
      for (var x = 0; x < picture.width; x++) {
        paint.color = Color(picture.pixel(x, y));
        if (paint.color.a > 0) {
          canvas.drawRect(Rect.fromLTWH(x * w, y * h, w, h), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(PicturePainter old) =>
      old.picture != picture || old.revision != revision;
}

/// A cursor at its real size, moving as it will, on a light and a dark
/// ground.
class CursorPreview extends StatefulWidget {
  const CursorPreview({required this.frames, super.key});

  /// The pictures shown in turn, each with its time in 1/60 s.
  final List<(BitmapDocument, int)> frames;

  @override
  State<CursorPreview> createState() => _CursorPreviewState();
}

class _CursorPreviewState extends State<CursorPreview> {
  Timer? _timer;
  int _at = 0;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(CursorPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.frames.length < 2) {
      _timer?.cancel();
      _timer = null;
    } else if (_timer == null) {
      _schedule();
    }
  }

  void _schedule() {
    if (widget.frames.length < 2) return;
    final (_, jiffies) = widget.frames[_at % widget.frames.length];
    _timer = Timer(jiffiesToDuration(jiffies.clamp(1, 600)), () {
      setState(() => _at = (_at + 1) % widget.frames.length);
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (picture, _) = widget.frames[_at % widget.frames.length];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final ground in const [Color(0xFFEEEEEE), Color(0xFF222222)])
          Container(
            color: ground,
            padding: const EdgeInsets.all(8),
            child: CustomPaint(
              size: Size(picture.width.toDouble(), picture.height.toDouble()),
              painter: PicturePainter(picture),
            ),
          ),
      ],
    );
  }
}
