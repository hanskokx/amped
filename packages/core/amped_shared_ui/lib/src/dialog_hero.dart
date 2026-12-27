import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// The emblem at the top of the app's dialogs: [icon] on a soft round plate
/// tinted with [foreground], so a sparse dialog reads as a question or an
/// invitation rather than a wall of text.
class DialogHero extends StatelessWidget {
  const DialogHero({
    required this.icon,
    required this.foreground,
    this.dimension = 64,
    super.key,
  });

  /// What the dialog is about.
  final IconData icon;

  /// The icon's colour, and the tint of the plate behind it.
  final Color foreground;

  /// How wide the plate is.
  final double dimension;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: foreground.withAlpha(38),
        ),
        child: Padding(
          padding: EdgeInsets.all(dimension * 0.25),
          child: PlatformGlyph(icon, size: dimension * 0.5, color: foreground),
        ),
      ),
    );
  }
}
