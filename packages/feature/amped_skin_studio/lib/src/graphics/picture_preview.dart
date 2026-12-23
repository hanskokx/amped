import "dart:math";

import "package:material_ui/material_ui.dart";

import "bitmap_document.dart";
import "canvas_view.dart";
import "cursor_preview.dart";

/// The whole picture, as large as fits. While the editor shows only a part of
/// it, the rest is shaded, and a tap or drag moves the editor there.
class PicturePreview extends StatelessWidget {
  const PicturePreview({required this.picture, this.view, super.key});

  final BitmapDocument picture;
  final CanvasView? view;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = min(
            constraints.maxWidth / picture.width,
            constraints.maxHeight / picture.height,
          );
          if (scale <= 0) return const SizedBox.shrink();
          void pan(Offset at) => view?.pan?.call(at / scale);
          return Center(
            child: MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: GestureDetector(
                onTapDown: (d) => pan(d.localPosition),
                onPanUpdate: (d) => pan(d.localPosition),
                child: ListenableBuilder(
                  listenable: view ?? const AlwaysStoppedAnimation<int>(0),
                  builder: (context, _) => CustomPaint(
                    size: Size(picture.width * scale, picture.height * scale),
                    painter: PicturePainter(picture),
                    foregroundPainter: ViewportPainter(view?.visible, picture),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Shades what is outside [visible] and outlines it.
class ViewportPainter extends CustomPainter {
  ViewportPainter(this.visible, this.picture);

  final Rect? visible;
  final BitmapDocument picture;

  /// Whether there is anything to shade.
  bool get zoomed {
    final shown = visible;
    return shown != null &&
        (shown.width < picture.width || shown.height < picture.height);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!zoomed) return;
    final scale = size.width / picture.width;
    final rect = Rect.fromLTWH(
      visible!.left * scale,
      visible!.top * scale,
      visible!.width * scale,
      visible!.height * scale,
    );
    canvas
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(Offset.zero & size),
          Path()..addRect(rect),
        ),
        Paint()..color = const Color(0x99000000),
      )
      ..drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFFFFFF),
      );
  }

  @override
  bool shouldRepaint(ViewportPainter old) =>
      old.visible != visible || old.picture != picture;
}
