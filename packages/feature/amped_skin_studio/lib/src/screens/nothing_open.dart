import "dart:math";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// What an empty pane shows: a paintbrush, and for somebody new the way to
/// the reference, with an arrow to where it stays.
class NothingOpen extends StatefulWidget {
  const NothingOpen({this.onReference, super.key});

  /// Opens the reference; null while it is open, when there is nothing to
  /// point at.
  final VoidCallback? onReference;

  @override
  State<NothingOpen> createState() => _NothingOpenState();
}

class _NothingOpenState extends State<NothingOpen> {
  // The pane and the line the arrow leaves from, found as it is painted.
  final GlobalKey _pane = GlobalKey();
  final GlobalKey _from = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final open = widget.onReference;
        // A small pane has no room for the arrow between it and its corner.
        final roomy =
            constraints.maxWidth >= 480 && constraints.maxHeight >= 300;
        return CustomPaint(
          key: _pane,
          foregroundPainter: open != null && roomy
              ? _ArrowPainter(
                  context.amped.accentSoftest,
                  pane: _pane,
                  from: _from,
                )
              : null,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  CustomPaint(
                    size: const Size.square(160),
                    painter: _BrushPainter(
                      context.amped.accentSoft,
                      context.amped.hot,
                    ),
                  ),
                  Text(
                    l10n.skinStudioNothingOpen,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (open != null) ...[
                    Text(
                      key: _from,
                      l10n.skinStudioNewToStudio,
                      textAlign: TextAlign.center,
                    ),
                    PlatformTextButton(
                      onPressed: open,
                      child: Text(l10n.skinStudioOpenReference),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A dashed line from the end of the words to the reference's button, beside
/// the top right corner of the pane, with a loop on the way.
class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.color, {required this.pane, required this.from});

  final Color color;
  final GlobalKey pane;
  final GlobalKey from;

  // How far down the pane the middle of the button is.
  static const double _button = 23;

  @override
  void paint(Canvas canvas, Size size) {
    final words = from.currentContext?.findRenderObject();
    final around = pane.currentContext?.findRenderObject();
    if (words is! RenderBox || around == null) return;
    final box = words.localToGlobal(Offset.zero, ancestor: around) & words.size;
    final start = Offset(box.right + 12, box.center.dy);
    final tip = Offset(size.width - 3, _button);
    final (across, up) = (tip.dx - start.dx, start.dy - tip.dy);
    if (across < 60 || up < 80) return;
    // The loop is crossed where the line comes to it and leaves it.
    final loop = Offset(start.dx + across * 0.45, start.dy - up * 0.25);
    final r = min(46.0, across * 0.24);
    final into = loop + Offset(r * 0.2, 0);
    final out = loop - Offset(r * 0.2, 0);
    // Where the line levels off, to run flat into the head.
    final level = tip - Offset(min(48, across * 0.25), 0);
    final lean = Offset(r, -r * 0.7);
    final curve = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        start.dx + across * 0.25,
        start.dy,
        into.dx - lean.dx,
        into.dy - lean.dy,
        into.dx,
        into.dy,
      )
      ..cubicTo(
        into.dx + lean.dx * 2.2,
        into.dy + lean.dy * 3,
        out.dx - lean.dx * 2.2,
        out.dy + lean.dy * 3,
        out.dx,
        out.dy,
      )
      // On to the button, which it comes to from the left.
      ..cubicTo(
        out.dx + lean.dx * 1.6,
        out.dy - lean.dy * 1.6,
        level.dx - across * 0.2,
        level.dy,
        level.dx,
        level.dy,
      )
      ..lineTo(tip.dx, tip.dy);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (final metric in curve.computeMetrics()) {
      for (var at = 0.0; at < metric.length - 10; at += 12) {
        canvas.drawPath(metric.extractPath(at, at + 6), line);
      }
    }
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx - 10, tip.dy - 7)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(tip.dx - 10, tip.dy + 7),
      line,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => true;
}

/// A paintbrush in square pixels, in the app's colors.
class _BrushPainter extends CustomPainter {
  const _BrushPainter(this.accent, this.hot);

  final Color accent;
  final Color hot;

  // One letter a pixel; a dot is nothing.
  static const List<String> _art = [
    "................................",
    ".........................oo.....",
    "........................olHo....",
    "......................oolHHHo...",
    ".....................ollHHHho...",
    "....................ollHHHhhho..",
    "...................ollHHHhhho...",
    "...................olHHHhhho....",
    "........s.........olHHHhhho.....",
    ".......sss.......olHHHhhho......",
    "........s.......olHHHhhho.......",
    "...............olHHHhhho........",
    "..............ollHHhhho.........",
    "...........o.ollHHhhoo..........",
    "..........oWollHHhho............",
    ".........oWWflHHhho.............",
    "......oooWWFffHhho..............",
    ".....obbWWffFffho..........s....",
    "....obbbbFFfffffo.........sss...",
    "....opbbBBFfffffo..........s....",
    "...opppBBBBffffo................",
    "...opppPBBBBfoo.................",
    "...oppPPPBBBBo..................",
    "...opPPPPPBBBo.............o....",
    "...opPPPPPPBBo..ooo.......oPo...",
    "...oPPPPPPPooooopppooo...oPo....",
    "....ooooooooopppPPPpppo.oPo.....",
    "..ooo..ooooppPPPPPPPPPpo.o......",
    ".opppooppppPPPPPooooooPo........",
    ".oPPPppPPPPPPooo......o.........",
    "..ooPPPPPPPoo...................",
    "....oPPoooo.....................",
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final colors = <String, Color>{
      "o": Color.lerp(accent, const Color(0xFF000000), 0.75)!,
      "H": Color.lerp(accent, const Color(0xFF5B21B6), 0.45)!,
      "h": Color.lerp(accent, const Color(0xFF3B0F80), 0.65)!,
      "l": Color.lerp(accent, const Color(0xFFFFFFFF), 0.35)!,
      "F": const Color(0xFFC4C8D6),
      "f": const Color(0xFF808496),
      "W": const Color(0xFFF5F6FC),
      "B": const Color(0xFF5C4642),
      "b": const Color(0xFF8A6C60),
      "P": hot,
      "p": const Color(0xFFFFA85C),
      "s": const Color(0xFFFFE282),
    };
    final pixel = size.width / _art.length;
    final paint = Paint()..isAntiAlias = false;
    for (final (y, row) in _art.indexed) {
      for (var x = 0; x < row.length; x++) {
        final color = colors[row[x]];
        if (color == null) continue;
        canvas.drawRect(
          Rect.fromLTWH(x * pixel, y * pixel, pixel, pixel),
          paint..color = color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BrushPainter old) =>
      old.accent != accent || old.hot != hot;
}
