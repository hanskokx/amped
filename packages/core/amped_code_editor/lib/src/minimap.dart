import "dart:math";

import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "language.dart";

/// The text in small beside the editor, in the editor's colors, with the part
/// on screen framed and the lines with problems marked. A tap goes there and a
/// drag moves the frame.
///
/// A text too long for the room scrolls in it as the editor scrolls. The marks
/// at its right edge stand for the whole text, so a problem out of its sight
/// still shows.
class Minimap extends StatelessWidget {
  const Minimap({
    required this.lines,
    required this.spans,
    required this.scroll,
    required this.lineHeight,
    this.hidden = const {},
    this.errors = const {},
    this.warnings = const {},
    super.key,
  });

  final List<String> lines;

  /// The colored stretches of the whole text, by offset.
  final List<CodeSpan> spans;
  final ScrollController scroll;

  /// The height of a line in the editor.
  final double lineHeight;

  /// The lines folded away, and those with problems, from 0.
  final Set<int> hidden;
  final Set<int> errors;
  final Set<int> warnings;

  static const double width = 64;

  /// The height of a line here.
  static const double row = 3;

  /// How far down the text the map starts, for [height] of room.
  static double shiftFor(ScrollController scroll, double tall, double height) {
    if (tall <= height || !scroll.hasClients) return 0;
    final view = scroll.position;
    if (!view.hasContentDimensions || view.maxScrollExtent <= 0) return 0;
    final part = (view.pixels / view.maxScrollExtent).clamp(0, 1);
    return part * (tall - height);
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (var i = 0; i < lines.length; i++)
        if (!hidden.contains(i)) i,
    ];
    final starts = List<int>.filled(lines.length, 0);
    for (var i = 1; i < lines.length; i++) {
      starts[i] = starts[i - 1] + lines[i - 1].length + 1;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final tall = shown.length * row;
        void scrollTo(double offset) => scroll.jumpTo(
          offset.clamp(0, scroll.position.maxScrollExtent),
        );
        void go(Offset at) {
          if (!scroll.hasClients) return;
          final line = (at.dy + shiftFor(scroll, tall, height)) / row;
          scrollTo(
            line * lineHeight - scroll.position.viewportDimension / 2,
          );
        }

        // The frame follows the pointer, however far the map itself scrolls.
        void drag(double by) {
          if (!scroll.hasClients) return;
          final view = scroll.position;
          final frame = view.viewportDimension / lineHeight * row;
          final travel = min(tall, height) - frame;
          final ratio = tall > height && travel > 0
              ? view.maxScrollExtent / travel
              : lineHeight / row;
          scrollTo(view.pixels + by * ratio);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (tap) => go(tap.localPosition),
          onVerticalDragUpdate: (update) => drag(update.delta.dy),
          child: SizedBox(
            width: width,
            height: height,
            child: ClipRect(
              child: CustomPaint(painter: _MinimapPainter(this, shown, starts)),
            ),
          ),
        );
      },
    );
  }
}

class _MinimapPainter extends CustomPainter {
  _MinimapPainter(this.map, this.shown, this.starts)
    : super(repaint: map.scroll);

  final Minimap map;

  /// The lines drawn, and the offset each line of the text starts at.
  final List<int> shown;
  final List<int> starts;

  static const double _left = 4;
  static const double _edge = 4;

  @override
  void paint(Canvas canvas, Size size) {
    const row = Minimap.row;
    final tall = shown.length * row;
    final shift = Minimap.shiftFor(map.scroll, tall, size.height);
    final first = max(0, shift ~/ row);
    for (var i = first; i < shown.length; i++) {
      final y = i * row - shift;
      if (y > size.height) break;
      final line = shown[i];
      final mark = _markOf(line);
      if (mark != null) {
        canvas.drawRect(
          Rect.fromLTWH(0, y, size.width, row),
          Paint()..color = mark.withValues(alpha: 0.35),
        );
      }
      _text(canvas, size, line, y);
    }

    // Where the problems are in the whole text.
    final whole = min(tall, size.height);
    for (var i = 0; i < shown.length; i++) {
      final mark = _markOf(shown[i]);
      if (mark == null) continue;
      canvas.drawRect(
        Rect.fromLTWH(
          size.width - _edge,
          i / shown.length * whole,
          _edge,
          max(2, whole / shown.length),
        ),
        Paint()..color = mark,
      );
    }

    final scroll = map.scroll;
    if (!scroll.hasClients || !scroll.position.hasContentDimensions) return;
    final view = scroll.position;
    final frame = Rect.fromLTWH(
      0,
      view.pixels / map.lineHeight * row - shift,
      size.width,
      view.viewportDimension / map.lineHeight * row,
    );
    canvas
      ..drawRect(
        frame,
        Paint()..color = AmpedColors.accentSoft.withValues(alpha: 0.18),
      )
      ..drawRect(
        frame.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = AmpedColors.accentSoft,
      );
  }

  Color? _markOf(int line) => map.errors.contains(line)
      ? AmpedColors.bad
      : map.warnings.contains(line)
      ? AmpedColors.hot
      : null;

  // A line's words as blocks, a pixel a character, in their colors.
  void _text(Canvas canvas, Size size, int line, double y) {
    final text = map.lines[line];
    final start = starts[line];
    // The first stretch that ends past the line's start.
    var low = 0;
    var high = map.spans.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (map.spans[middle].end <= start) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    var x = _left;
    var from = x;
    Color? running;
    void flush() {
      final color = running;
      if (color != null && x > from) {
        canvas.drawRect(
          Rect.fromLTRB(from, y, x, y + Minimap.row - 1),
          Paint()..color = color.withValues(alpha: 0.75),
        );
      }
      running = null;
    }

    for (var i = 0; i < text.length && x < size.width - _edge; i++) {
      final unit = text[i];
      if (unit == " " || unit == "\t") {
        flush();
        x += unit == "\t" ? 2 : 1;
        continue;
      }
      while (low < map.spans.length && map.spans[low].end <= start + i) {
        low++;
      }
      final span = low < map.spans.length && map.spans[low].start <= start + i
          ? map.spans[low]
          : null;
      final color = AmpedColors.syntax[span?.kind] ?? AmpedColors.text;
      if (color != running) {
        flush();
        running = color;
        from = x;
      }
      x++;
    }
    flush();
  }

  @override
  bool shouldRepaint(_MinimapPainter old) => true;
}
