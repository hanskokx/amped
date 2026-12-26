import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// The header a Preferences page opens with: its icon and name — the same
/// icon the sidebar shows the page by — an optional hint under them, and an
/// optional action at the end. Every page begins with one, so pages look
/// alike however they are built.
class PreferencesPageHeader extends StatelessWidget {
  const PreferencesPageHeader({
    required this.icon,
    required this.text,
    this.hint,
    this.trailing,
    super.key,
  });

  /// The page's icon, as the sidebar shows it.
  final IconData icon;

  /// The page's name.
  final String text;

  /// A line of explanation under the name, if it has one.
  final String? hint;

  /// An action at the end of the header, if the page has one.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            PlatformGlyph(icon, size: 24, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: theme.textTheme.titleMedium),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        if (hint != null) ...[
          const SizedBox(height: 6),
          Text(hint!, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}
