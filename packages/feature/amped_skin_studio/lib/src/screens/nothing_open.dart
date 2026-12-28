import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// What an empty pane shows: a paintbrush, and for somebody new the way to
/// the reference, with an arrow to where it stays.
class NothingOpen extends StatelessWidget {
  const NothingOpen({this.onReference, super.key});

  /// Opens the reference; null while it is open, when there is nothing to
  /// point at.
  final VoidCallback? onReference;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final open = onReference;
        // A small pane has no room for the arrow between it and its corner.
        final roomy =
            constraints.maxWidth >= 480 && constraints.maxHeight >= 420;
        return Stack(
          children: [
            if (open != null && roomy)
              Positioned(
                left: constraints.maxWidth / 2 + 130,
                right: 8,
                top: 12,
                bottom: constraints.maxHeight / 2 - 150,
                child: CustomPaint(
                  painter: _ArrowPainter(context.amped.accentSoft),
                ),
              ),
            Center(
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
          ],
        );
      },
    );
  }
}

/// A curve from the middle up into the corner where the reference is.
class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 40 || size.height < 40) return;
    final tip = Offset(size.width, 10);
    final turn = Offset(size.width * 0.85, size.height * 0.75);
    final curve = Path()
      ..moveTo(0, size.height)
      ..quadraticBezierTo(turn.dx, turn.dy, tip.dx, tip.dy);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (final metric in curve.computeMetrics()) {
      for (var at = 0.0; at < metric.length - 6; at += 16) {
        canvas.drawPath(metric.extractPath(at, at + 9), line);
      }
    }
    // The head lies along the curve where it ends.
    final along = tip - turn;
    final back = along / along.distance * 14;
    final side = Offset(-back.dy, back.dx) * 0.6;
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx - back.dx + side.dx, tip.dy - back.dy + side.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(tip.dx - back.dx - side.dx, tip.dy - back.dy - side.dy),
      line,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.color != color;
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
