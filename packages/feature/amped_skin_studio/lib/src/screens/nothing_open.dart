import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// What an empty pane shows: a paintbrush, and for somebody new the way to
/// the reference.
class NothingOpen extends StatelessWidget {
  const NothingOpen({this.onReference, this.point = false, super.key});

  /// Opens the reference; null while it is open.
  final VoidCallback? onReference;

  /// Whether to point at the reference's button, beside the top right corner:
  /// for somebody who has not opened it yet.
  final bool point;

  // How far down the pane the middle of the button is.
  static const double _button = 23;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final open = onReference;
    return Stack(
      children: [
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
        if (open != null && point)
          const Positioned(
            right: 6,
            top: _button - ReferencePointer.height / 2,
            child: IgnorePointer(child: ReferencePointer()),
          ),
      ],
    );
  }
}

/// A small arrow pointing right, which bobs toward what it points at. It keeps
/// still where animations are turned off.
class ReferencePointer extends StatefulWidget {
  const ReferencePointer({super.key});

  static const double height = 18;

  @override
  State<ReferencePointer> createState() => _ReferencePointerState();
}

class _ReferencePointerState extends State<ReferencePointer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _bob.stop();
    } else if (!_bob.isAnimating) {
      _bob.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _bob,
    builder: (context, child) => Transform.translate(
      offset: Offset(-6 * Curves.easeInOut.transform(_bob.value), 0),
      child: child,
    ),
    child: CustomPaint(
      size: const Size(26, ReferencePointer.height),
      painter: _ArrowPainter(context.amped.accentSoft),
    ),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final (w, h) = (size.width, size.height);
    canvas.drawPath(
      Path()..addPolygon([
        Offset(0, h * 0.34),
        Offset(w * 0.55, h * 0.34),
        Offset(w * 0.55, 0),
        Offset(w, h / 2),
        Offset(w * 0.55, h),
        Offset(w * 0.55, h * 0.66),
        Offset(0, h * 0.66),
      ], true),
      Paint()..color = color,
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
