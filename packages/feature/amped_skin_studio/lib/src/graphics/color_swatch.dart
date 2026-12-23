import "package:amped_studio_ui/amped_studio_ui.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

/// A square of one color, to tap or to show which color is used.
class PaintSwatch extends StatelessWidget {
  const PaintSwatch({
    required this.color,
    required this.label,
    this.onTap,
    this.selected = false,
    this.size = 20,
    this.onRemove,
    this.onMenu,
    super.key,
  });

  final int color;

  /// What a screen reader says.
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final double size;

  /// What an Alt-click does.
  final VoidCallback? onRemove;

  /// Told where a right click or long press was, for a menu there.
  final ValueChanged<Offset>? onMenu;

  static String hex(int color) =>
      (color & 0xFFFFFF).toRadixString(16).padLeft(6, "0");

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: "$label #${hex(color)}",
      child: GestureDetector(
        onSecondaryTapUp: onMenu == null
            ? null
            : (tap) => onMenu!(tap.globalPosition),
        onLongPressStart: onMenu == null
            ? null
            : (press) => onMenu!(press.globalPosition),
        child: Pressable(
          onPressed: onTap == null
              ? null
              : () {
                  final remove = HardwareKeyboard.instance.isAltPressed
                      ? onRemove
                      : null;
                  (remove ?? onTap!)();
                },
          builder: (context, state) => Container(
            width: size,
            height: size,
            foregroundDecoration: BoxDecoration(
              border: Border.all(
                width: selected || state.focused ? 2 : 1,
                color: selected || state.focused
                    ? AmpedColors.accentSoft
                    : AmpedColors.line,
              ),
            ),
            child: color >>> 24 == 0
                ? const CustomPaint(painter: _ClearPainter())
                : ColoredBox(color: Color(color)),
          ),
        ),
      ),
    );
  }
}

/// The checks that stand for no color.
class _ClearPainter extends CustomPainter {
  const _ClearPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 4;
    final light = Paint()..color = const Color(0xFFCCCCCC);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    for (var y = 0; y < 4; y++) {
      for (var x = y.isEven ? 1 : 0; x < 4; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), light);
      }
    }
  }

  @override
  bool shouldRepaint(_ClearPainter old) => false;
}
