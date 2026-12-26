import "package:material_ui/material_ui.dart";

import "icons.dart";
import "platform_look.dart";

/// An [Icon] the app names by its Material icon, drawn from the platform's own
/// set.
class PlatformGlyph extends StatelessWidget {
  const PlatformGlyph(
    this.icon, {
    this.size,
    this.color,
    this.semanticLabel,
    this.shadows,
    super.key,
  });

  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) => Icon(
    icon == null ? null : platformIconFor(icon!, PlatformLookScope.of(context)),
    size: size,
    color: color,
    semanticLabel: semanticLabel,
    shadows: shadows,
  );
}
