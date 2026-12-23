import "dart:math";

import "package:amped_theme/amped_theme.dart";
import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";

/// The whole text in small beside the editor: a line for each line, with the
/// part on screen marked. A tap or a drag goes there.
class Minimap extends StatelessWidget {
  const Minimap({required this.lines, required this.scroll, super.key});

  final List<String> lines;
  final ScrollController scroll;

  static const double width = 64;

  @override
  Widget build(BuildContext context) {
    const color = AmpedColors.text;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Each line two pixels, or less where they would not fit.
        final row = min(2.0, constraints.maxHeight / max(1, lines.length));
        void go(Offset at) {
          if (!scroll.hasClients) return;
          final view = scroll.position;
          final whole = view.maxScrollExtent + view.viewportDimension;
          final part = at.dy / max(1, lines.length * row);
          scroll.jumpTo(
            (part * whole - view.viewportDimension / 2).clamp(
              0,
              view.maxScrollExtent,
            ),
          );
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (tap) => go(tap.localPosition),
          onVerticalDragUpdate: (drag) => go(drag.localPosition),
          child: SizedBox(
            width: width,
            height: constraints.maxHeight,
            child: CustomPaint(
              painter: _MinimapPainter(lines, row, scroll, color),
            ),
          ),
        );
      },
    );
  }
}

class _MinimapPainter extends CustomPainter {
  _MinimapPainter(this.lines, this.row, this.scroll, this.color)
    : super(repaint: scroll);

  final List<String> lines;
  final double row;
  final ScrollController scroll;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = color.withValues(alpha: 0.35);
    for (final (i, line) in lines.indexed) {
      final text = line.trimLeft();
      if (text.isEmpty) continue;
      final left = 4.0 + (line.length - text.length);
      canvas.drawRect(
        Rect.fromLTWH(
          left,
          i * row,
          min(text.length.toDouble(), max(0, size.width - left)),
          row * 0.7,
        ),
        ink,
      );
    }
    if (!scroll.hasClients || !scroll.position.hasContentDimensions) return;
    final view = scroll.position;
    final whole = view.maxScrollExtent + view.viewportDimension;
    final tall = lines.length * row;
    canvas.drawRect(
      Rect.fromLTWH(
        0,
        view.pixels / whole * tall,
        size.width,
        min(1, view.viewportDimension / whole) * tall,
      ),
      Paint()..color = color.withValues(alpha: 0.1),
    );
  }

  @override
  bool shouldRepaint(_MinimapPainter old) =>
      !listEquals(old.lines, lines) || old.row != row || old.color != color;
}
