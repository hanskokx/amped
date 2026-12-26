import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// The button of a preferences page that opens the studio making what the page
/// picks from, such as skins or visualizers. It goes across from the page's
/// title, as its header's trailing widget.
class PreferencesStudioButton extends StatelessWidget {
  const PreferencesStudioButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PlatformOutlinedButton.icon(
    onPressed: onPressed,
    icon: PlatformGlyph(icon, size: 18),
    label: Text(label),
  );
}
