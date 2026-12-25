import "package:amped_classic_skin/amped_classic_skin.dart" show PlEditConfig;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";
import "sprite_label.dart";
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
    this.cursor,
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

  /// The skin's cursor of a name such as `posbar`, or null when it has none.
  final SkinPointer? Function(String name)? cursor;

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
                  child: _Window(
                    window: window,
                    parts: parts[window]!,
                    songs: window == ClassicWindow.playlist ? songs : const [],
                    view: this,
                    outline: outline,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// The sprite of the topmost of [parts] at [x], [y].
  static ClassicSprite? spriteAt(List<WindowPart> parts, int x, int y) =>
      partAt(parts, x, y)?.$1;

  /// The topmost of [parts] at [x], [y].
  static WindowPart? partAt(List<WindowPart> parts, int x, int y) {
    for (final part in parts.reversed) {
      final (sprite, left, top) = part;
      if (x >= left && x < left + sprite.w && y >= top && y < top + sprite.h) {
        return part;
      }
    }
    return null;
  }
}

/// A cursor picture and the pixel of it that is the pointer's place.
typedef SkinPointer = ({BitmapDocument picture, int x, int y});

/// One window. The part under the pointer is outlined and named, and the
/// pointer is the one the skin shows there.
class _Window extends StatefulWidget {
  const _Window({
    required this.window,
    required this.parts,
    required this.songs,
    required this.view,
    required this.outline,
  });

  final ClassicWindow window;
  final List<WindowPart> parts;
  final List<ExampleSong> songs;
  final ClassicWindowView view;
  final Color outline;

  @override
  State<_Window> createState() => _WindowState();
}

class _WindowState extends State<_Window> {
  Offset? _at;

  @override
  Widget build(BuildContext context) {
    const zoom = ClassicWindowView.zoom;
    final at = _at;
    final (x, y) = at == null ? (0, 0) : (at.dx ~/ zoom, at.dy ~/ zoom);
    final under = at == null
        ? null
        : ClassicWindowView.partAt(widget.parts, x, y);
    final pointer = at == null
        ? null
        : widget.view.cursor?.call(cursorAt(widget.window, x, y));
    return MouseRegion(
      cursor: pointer == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.none,
      onHover: (event) => setState(() => _at = event.localPosition),
      onExit: (_) => setState(() => _at = null),
      child: GestureDetector(
        onTapUp: (tap) {
          final sprite = ClassicWindowView.spriteAt(
            widget.parts,
            tap.localPosition.dx ~/ zoom,
            tap.localPosition.dy ~/ zoom,
          );
          if (sprite != null) widget.view.onPick(sprite);
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CustomPaint(
              size: Size(
                (widget.window.width * zoom).toDouble(),
                (widget.window.height * zoom).toDouble(),
              ),
              painter: _WindowPainter(
                parts: widget.parts,
                songs: widget.songs,
                listColors: widget.view.listColors,
                sheet: widget.view.sheet,
                picked: widget.view.picked,
                hovered: under,
                outline: widget.outline,
              ),
            ),
            if (under != null)
              Positioned(
                left: at!.dx + 12,
                top: at.dy + 16,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.amped.dialog,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: context.amped.overlayLine),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      child: Text(
                        spriteLabel(under.$1.id),
                        style: AmpedText.rem(0.75, color: context.amped.text),
                      ),
                    ),
                  ),
                ),
              ),
            if (pointer != null)
              Positioned(
                left: at!.dx - pointer.x * zoom,
                top: at.dy - pointer.y * zoom,
                child: IgnorePointer(
                  child: CustomPaint(
                    size: Size(
                      (pointer.picture.width * zoom).toDouble(),
                      (pointer.picture.height * zoom).toDouble(),
                    ),
                    painter: _PointerPainter(pointer.picture),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// The pixels of [from] in [source], with their top left at [to], in runs of one
// color.
void _paintPixels(
  Canvas canvas,
  BitmapDocument from,
  Rect source,
  Offset to,
) {
  const z = ClassicWindowView.zoom;
  final paint = Paint()..isAntiAlias = false;
  final left = source.left.toInt(), top = source.top.toInt();
  final width = source.width.toInt(), height = source.height.toInt();
  for (var y = 0; y < height && top + y < from.height; y++) {
    var x = 0;
    while (x < width && left + x < from.width) {
      final color = from.pixel(left + x, top + y);
      var end = x + 1;
      while (end < width &&
          left + end < from.width &&
          from.pixel(left + end, top + y) == color) {
        end++;
      }
      canvas.drawRect(
        Rect.fromLTWH(
          (to.dx + x) * z,
          (to.dy + y) * z,
          (end - x) * z * 1.0,
          z * 1.0,
        ),
        paint..color = Color(color),
      );
      x = end;
    }
  }
}

class _PointerPainter extends CustomPainter {
  const _PointerPainter(this.picture);

  final BitmapDocument picture;

  @override
  void paint(Canvas canvas, Size size) => _paintPixels(
    canvas,
    picture,
    Rect.fromLTWH(0, 0, picture.width * 1.0, picture.height * 1.0),
    Offset.zero,
  );

  @override
  bool shouldRepaint(_PointerPainter old) => true;
}

class _WindowPainter extends CustomPainter {
  const _WindowPainter({
    required this.parts,
    required this.songs,
    required this.listColors,
    required this.sheet,
    required this.picked,
    required this.hovered,
    required this.outline,
  });

  final WindowPart? hovered;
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
      _paintPixels(
        canvas,
        from,
        Rect.fromLTWH(
          sprite.x * 1.0,
          sprite.y * 1.0,
          sprite.w * 1.0,
          sprite.h * 1.0,
        ),
        Offset(left * 1.0, top * 1.0),
      );
    }
    if (hovered case (final sprite, final left, final top)) {
      canvas.drawRect(
        Rect.fromLTWH(
          left * z * 1.0,
          top * z * 1.0,
          sprite.w * z * 1.0,
          sprite.h * z * 1.0,
        ),
        Paint()..color = outline.withValues(alpha: 0.3),
      );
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
