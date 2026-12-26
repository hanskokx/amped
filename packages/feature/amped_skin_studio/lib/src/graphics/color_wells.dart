import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "color_swatch.dart";
import "paint_state.dart";

/// The foreground color over the background color, with a button to swap them
/// and one to go back to black and white.
class ColorWells extends StatelessWidget {
  const ColorWells({required this.paint, this.onChoose, super.key});

  final PaintState paint;

  /// Told after a color was picked here to be edited.
  final VoidCallback? onChoose;

  void _choose({required bool background}) {
    paint.editingBackground = background;
    onChoose?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return SizedBox.square(
      dimension: 44,
      child: Stack(
        children: [
          Positioned(
            right: 0,
            bottom: 0,
            child: PaintSwatch(
              color: paint.background,
              label: l10n.skinStudioBackgroundColor,
              size: 28,
              selected: paint.editingBackground,
              onTap: () => _choose(background: true),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            child: PaintSwatch(
              color: paint.color,
              label: l10n.skinStudioForegroundColor,
              size: 28,
              selected: !paint.editingBackground,
              onTap: () => _choose(background: false),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: _Corner(
              icon: Icons.swap_calls,
              label: l10n.skinStudioSwapColors,
              onPressed: paint.swap,
            ),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            child: _Corner(
              icon: Icons.filter_none,
              label: l10n.skinStudioDefaultColors,
              onPressed: paint.reset,
            ),
          ),
        ],
      ),
    );
  }
}

class _Corner extends StatelessWidget {
  const _Corner({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PlatformTooltip(
    message: label,
    child: Pressable(
      semanticLabel: label,
      onPressed: onPressed,
      builder: (context, state) => PlatformGlyph(
        icon,
        size: 14,
        color: state.hovered || state.focused
            ? context.amped.accentSoft
            : context.amped.text,
      ),
    ),
  );
}
