import "package:amped_classic_skin/amped_classic_skin.dart" show PlEditConfig;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";
import "window_state.dart";

/// The classic windows that show a part of the bitmap [sheet].
List<ClassicWindow> windowsOf(String sheet) => [
  for (final window in ClassicWindow.values)
    if (window.elements.any(
      (e) => e.sprites.any((id) => classicSprite(id)?.sheet == sheet),
    ))
      window,
];

/// The windows a classic bitmap builds, put together from the bitmaps as they
/// are. A tap picks the part drawn there, on whichever bitmap it is, and the
/// picked part is outlined.
class ClassicWindowView extends StatelessWidget {
  const ClassicWindowView({
    required this.windows,
    required this.sheet,
    required this.picked,
    required this.onPick,
    this.listColors = const PlEditConfig(),
    super.key,
  });

  /// The colors of the playlist's list, from the skin's `pledit.txt`.
  final PlEditConfig listColors;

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
    // The example songs of the playlist; the first is the one loaded.
    final songs = <ExampleSong>[
      (title: l10n.skinStudioExampleSong, length: "3:42"),
      (title: l10n.skinStudioExampleSecondSong, length: "4:08"),
      (title: l10n.skinStudioExampleThirdSong, length: "2:57"),
    ];
    final parts = {
      for (final window in windows)
        window: windowParts(
          window,
          has: (name) => sheet(name) != null,
          title: "1. ${songs.first.title}",
        ),
    };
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
                        parts[window]!,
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
                        parts: parts[window]!,
                        songs: window == ClassicWindow.playlist
                            ? songs
                            : const [],
                        listColors: listColors,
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

  /// The sprite of the topmost of [parts] at [x], [y].
  static ClassicSprite? spriteAt(List<WindowPart> parts, int x, int y) {
    for (final (sprite, left, top) in parts.reversed) {
      if (x >= left && x < left + sprite.w && y >= top && y < top + sprite.h) {
        return sprite;
      }
    }
    return null;
  }
}

class _WindowPainter extends CustomPainter {
  const _WindowPainter({
    required this.parts,
    required this.songs,
    required this.listColors,
    required this.sheet,
    required this.picked,
    required this.outline,
  });

  final List<WindowPart> parts;

  /// The playlist's rows; none for the other windows.
  final List<ExampleSong> songs;
  final PlEditConfig listColors;
  final BitmapDocument? Function(String name) sheet;
  final String? picked;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    const z = ClassicWindowView.zoom;
    final paint = Paint()..isAntiAlias = false;
    canvas.drawRect(Offset.zero & size, paint..color = Colors.black);
    final marks = <Rect>[];
    // The list is under the frame and the scroll thumb.
    if (songs.isNotEmpty) _paintList(canvas, z);
    for (final (sprite, left, top) in parts) {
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

  void _paintList(Canvas canvas, int z) {
    const list = Rect.fromLTRB(12, 20, 255, 194);
    final area = Rect.fromLTRB(
      list.left * z,
      list.top * z,
      list.right * z,
      list.bottom * z,
    );
    canvas.drawRect(area, Paint()..color = listColors.normalBg);
    for (final (i, song) in songs.indexed) {
      final top = (22 + i * 13) * z * 1.0;
      final style = TextStyle(
        color: i == 0 ? listColors.current : listColors.normal,
        fontFamily: listColors.fontName.isEmpty ? null : listColors.fontName,
        fontSize: 10.0 * z,
        height: 1.2,
      );
      final length = TextPainter(
        text: TextSpan(text: song.length, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final title = TextPainter(
        text: TextSpan(text: "${i + 1}. ${song.title}", style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: "…",
      )..layout(maxWidth: area.width - length.width - 8 * z);
      title
        ..paint(canvas, Offset(area.left + 2 * z, top))
        ..dispose();
      length
        ..paint(canvas, Offset(area.right - length.width - 2 * z, top))
        ..dispose();
    }
  }

  // The bitmaps change under the same documents, so it is always painted.
  @override
  bool shouldRepaint(_WindowPainter old) => true;
}
