import "package:amped_skin_project/amped_skin_project.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";

/// The classic windows that show a part of the bitmap [sheet].
List<ClassicWindow> windowsOf(String sheet) => [
  for (final window in ClassicWindow.values)
    if (window.elements.any(
      (e) => e.sprites.any((id) => classicSprite(id)?.sheet == sheet),
    ))
      window,
];

/// What a window draws of an element: its picture, or a slider's thumb, and
/// where. A slider's track is a layer of its own, so only the thumb is drawn,
/// in the middle.
(ClassicSprite, int, int)? placedSprite(ClassicElement element) {
  if (element.kind != ClassicElementKind.slider) {
    final sprite = classicSprite(element.image);
    return sprite == null ? null : (sprite, element.x, element.y);
  }
  final thumb = classicSprite(element.thumb ?? "");
  if (thumb == null) return null;
  return (
    thumb,
    element.x + ((element.w ?? thumb.w) - thumb.w) ~/ 2,
    element.y + ((element.h ?? thumb.h) - thumb.h) ~/ 2,
  );
}

/// The windows a classic bitmap builds, put together from the bitmaps as they
/// are. A tap picks the part drawn there, on whichever bitmap it is, and the
/// picked part is outlined.
class ClassicWindowView extends StatelessWidget {
  const ClassicWindowView({
    required this.windows,
    required this.sheet,
    required this.picked,
    required this.onPick,
    super.key,
  });

  final List<ClassicWindow> windows;

  /// The bitmap called by name, or null when the skin does not have it.
  final BitmapDocument? Function(String name) sheet;

  /// The id of the picked sprite.
  final String? picked;
  final ValueChanged<ClassicSprite> onPick;

  static const int zoom = 2;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final outline = Theme.of(context).colorScheme.primary;
    return SingleChildScrollView(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final window in windows)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  label: l10n.skinStudioWindowView,
                  child: GestureDetector(
                    onTapUp: (tap) {
                      final sprite = spriteAt(
                        window,
                        tap.localPosition.dx ~/ zoom,
                        tap.localPosition.dy ~/ zoom,
                      );
                      if (sprite != null) onPick(sprite);
                    },
                    child: CustomPaint(
                      size: Size(
                        (window.width * zoom).toDouble(),
                        (window.height * zoom).toDouble(),
                      ),
                      painter: _WindowPainter(
                        window: window,
                        sheet: sheet,
                        picked: picked,
                        outline: outline,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The sprite of the topmost element of [window] at [x], [y].
  static ClassicSprite? spriteAt(ClassicWindow window, int x, int y) {
    for (final element in window.elements.reversed) {
      final placed = placedSprite(element);
      if (placed == null) continue;
      final (sprite, left, top) = placed;
      if (x >= left && x < left + sprite.w && y >= top && y < top + sprite.h) {
        return sprite;
      }
    }
    return null;
  }
}

class _WindowPainter extends CustomPainter {
  const _WindowPainter({
    required this.window,
    required this.sheet,
    required this.picked,
    required this.outline,
  });

  final ClassicWindow window;
  final BitmapDocument? Function(String name) sheet;
  final String? picked;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    const z = ClassicWindowView.zoom;
    final paint = Paint()..isAntiAlias = false;
    canvas.drawRect(Offset.zero & size, paint..color = Colors.black);
    final marks = <Rect>[];
    for (final element in window.elements) {
      final placed = placedSprite(element);
      if (placed == null) continue;
      final (sprite, left, top) = placed;
      if (sprite.id == picked) {
        marks.add(
          Rect.fromLTWH(
            left * z * 1.0,
            top * z * 1.0,
            sprite.w * z * 1.0,
            sprite.h * z * 1.0,
          ),
        );
      }
      final from = sheet(sprite.sheet);
      if (from == null) continue;
      for (var y = 0; y < sprite.h && sprite.y + y < from.height; y++) {
        var x = 0;
        while (x < sprite.w && sprite.x + x < from.width) {
          final color = from.pixel(sprite.x + x, sprite.y + y);
          var end = x + 1;
          while (end < sprite.w &&
              sprite.x + end < from.width &&
              from.pixel(sprite.x + end, sprite.y + y) == color) {
            end++;
          }
          canvas.drawRect(
            Rect.fromLTWH(
              (left + x) * z * 1.0,
              (top + y) * z * 1.0,
              (end - x) * z * 1.0,
              z * 1.0,
            ),
            paint..color = Color(color),
          );
          x = end;
        }
      }
    }
    for (final mark in marks) {
      canvas.drawRect(
        mark,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = outline,
      );
    }
  }

  // The bitmaps change under the same documents, so it is always painted.
  @override
  bool shouldRepaint(_WindowPainter old) => true;
}
