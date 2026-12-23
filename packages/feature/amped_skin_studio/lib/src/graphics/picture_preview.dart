import "package:material_ui/material_ui.dart";

import "bitmap_document.dart";
import "cursor_preview.dart";

/// A picture at its real size and twice it.
class PicturePreview extends StatelessWidget {
  const PicturePreview({required this.picture, super.key});

  final BitmapDocument picture;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            for (final scale in const [1, 2])
              CustomPaint(
                size: Size(
                  (picture.width * scale).toDouble(),
                  (picture.height * scale).toDouble(),
                ),
                painter: PicturePainter(picture),
              ),
          ],
        ),
      ),
    );
  }
}
