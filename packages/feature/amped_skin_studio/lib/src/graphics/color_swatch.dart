import "package:amped_studio_ui/amped_studio_ui.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

/// A square of one color, to tap or to show which color is used.
class PaintSwatch extends StatelessWidget {
  const PaintSwatch({
    required this.color,
    required this.label,
    this.onTap,
    this.selected = false,
    this.size = 20,
    super.key,
  });

  final int color;

  /// What a screen reader says.
  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final double size;

  static String hex(int color) =>
      (color & 0xFFFFFF).toRadixString(16).padLeft(6, "0");

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: "$label #${hex(color)}",
      child: Pressable(
        onPressed: onTap,
        builder: (context, state) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Color(color),
            border: Border.all(
              width: selected || state.focused ? 2 : 1,
              color: selected || state.focused
                  ? AmpedColors.accentSoft
                  : AmpedColors.line,
            ),
          ),
        ),
      ),
    );
  }
}
