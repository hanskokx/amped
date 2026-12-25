import "package:amped_shared_ui/design.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

/// Where each line of the code is drawn: how tall each is, which is nothing
/// for a folded one and several rows for a wrapped one.
class CodeLayout {
  CodeLayout(this.heights)
    : _tops = List<double>.filled(heights.length + 1, 0) {
    for (var i = 0; i < heights.length; i++) {
      _tops[i + 1] = _tops[i] + heights[i];
    }
  }

  final List<double> heights;
  final List<double> _tops;

  int get count => heights.length;

  double top(int line) => _tops[line.clamp(0, heights.length)];

  double get height => _tops.last;

  /// The line, from 0, drawn [y] down the code; null past the ends.
  int? lineAt(double y) {
    for (var i = 0; i < heights.length; i++) {
      if (y >= _tops[i] && y < _tops[i + 1]) return i;
    }
    return null;
  }
}

/// The line numbers, with the breakpoints, the line a script is stopped at, the
/// line with an error and the arrows that fold blocks.
class CodeGutter extends StatelessWidget {
  const CodeGutter({
    required this.layout,
    required this.scroll,
    required this.style,
    required this.top,
    required this.regions,
    required this.folded,
    required this.onFold,
    required this.breakpoints,
    required this.foldLabel,
    required this.unfoldLabel,
    this.currentLine,
    this.errorLine,
    this.onTapLine,
    super.key,
  });

  final CodeLayout layout;

  /// How far the code is scrolled.
  final ScrollController scroll;
  final TextStyle style;

  /// The room above the first line.
  final double top;

  /// The blocks that fold, by the line, from 0, that stays in sight.
  final Map<int, int> regions;
  final Set<int> folded;
  final ValueChanged<int> onFold;

  /// Lines, from 1.
  final Set<int> breakpoints;
  final int? currentLine;
  final int? errorLine;
  final ValueChanged<int>? onTapLine;
  final String foldLabel;
  final String unfoldLabel;

  static const double _arrows = 16;

  /// The lines in sight, from 0: those not folded away.
  List<int> get lines => [
    for (var i = 0; i < layout.count; i++)
      if (layout.heights[i] > 0) i,
  ];

  @override
  Widget build(BuildContext context) {
    final digits = "${layout.count}".length;
    final width = 8.0 * digits + 24 + _arrows;
    return SizedBox(
      width: width < 54 ? 54 : width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: context.amped.line)),
        ),
        child: ClipRect(
          child: ListenableBuilder(
            listenable: scroll,
            builder: (context, _) {
              final offset = scroll.hasClients ? scroll.offset : 0.0;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (tap) {
                  final line = layout.lineAt(
                    tap.localPosition.dy + offset - top,
                  );
                  if (line != null) onTapLine?.call(line + 1);
                },
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ExcludeSemantics(
                        child: CustomPaint(
                          painter: _Numbers(
                            palette: context.amped,
                            this,
                            offset,
                            _arrows,
                          ),
                        ),
                      ),
                    ),
                    for (final line in regions.keys)
                      if (line < layout.count && layout.heights[line] > 0)
                        Positioned(
                          top: top + layout.top(line) - offset,
                          right: 0,
                          width: _arrows,
                          height: layout.heights[line],
                          child: GestureDetector(
                            key: ValueKey(("fold", line + 1)),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => onFold(line),
                            child: Semantics(
                              button: true,
                              label: folded.contains(line)
                                  ? unfoldLabel
                                  : foldLabel,
                              child: Align(
                                alignment: Alignment.topCenter,
                                child: RotatedBox(
                                  quarterTurns: folded.contains(line) ? 3 : 0,
                                  child: StudioIconView(
                                    StudioIcon.chevronDown,
                                    size: 12,
                                    color: context.amped.lineNumber,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Numbers extends CustomPainter {
  _Numbers(this.gutter, this.offset, this.arrows, {required this.palette});

  final AmpedPalette palette;

  final CodeGutter gutter;
  final double offset;
  final double arrows;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = gutter.layout;
    final painter = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i < layout.count; i++) {
      final height = layout.heights[i];
      if (height == 0) continue;
      final y = gutter.top + layout.top(i) - offset;
      if (y + height < 0) continue;
      if (y > size.height) break;
      final bad = i + 1 == gutter.errorLine;
      final stopped = i + 1 == gutter.currentLine;
      if (bad || stopped) {
        canvas.drawRect(
          Rect.fromLTWH(0, y, size.width, height),
          Paint()
            ..color = bad ? palette.bad : palette.hot.withValues(alpha: 0.35),
        );
      }
      if (gutter.breakpoints.contains(i + 1)) {
        canvas.drawCircle(
          Offset(8, y + gutter.style.fontSize! * 0.75),
          4,
          Paint()..color = palette.bad,
        );
      }
      painter
        ..text = TextSpan(
          text: "${i + 1}",
          style: gutter.style.copyWith(
            color: bad ? palette.onBad : palette.lineNumber,
          ),
        )
        ..layout();
      painter.paint(canvas, Offset(size.width - painter.width - arrows, y));
    }
    painter.dispose();
  }

  @override
  bool shouldRepaint(_Numbers old) => true;
}
