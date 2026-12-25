import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// A heading of a Preferences page or of a section in it, led by an icon.
class PrefsHeading extends StatelessWidget {
  const PrefsHeading({
    required this.icon,
    required this.text,
    this.hint,
    this.section = false,
    this.spaceAbove = true,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String text;

  /// Whether a section heading has room above it. Off where the caller keeps
  /// that room outside the heading, as a tappable heading does.
  final bool spaceAbove;

  /// A widget at the end of the heading's line, such as a chevron.
  final Widget? trailing;

  /// A line of explanation under the heading.
  final String? hint;

  /// A smaller heading for a section within a page.
  final bool section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      // Room above a section, to set it off from the one before.
      padding: EdgeInsets.only(top: section && spaceAbove ? 12 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlatformGlyph(
                icon,
                size: section ? 20 : 24,
                color: section ? theme.hintColor : theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: section
                      ? theme.textTheme.titleSmall
                      : theme.textTheme.titleMedium,
                ),
              ),
              ?trailing,
            ],
          ),
          if (hint != null) ...[
            const SizedBox(height: 6),
            Text(hint!, style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// A section heading and the card that groups its preferences.
class PreferencesGroup extends StatelessWidget {
  const PreferencesGroup({
    required this.icon,
    required this.title,
    required this.child,
    this.hint,
    this.expandChild = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final String? hint;
  final bool expandChild;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PrefsHeading(icon: icon, text: title, hint: hint, section: true),
      const SizedBox(height: 8),
      if (expandChild)
        Expanded(
          child: PlatformPanel(child: child),
        )
      else
        PlatformPanel(child: child),
    ],
  );
}

/// An outlined box around one option, accented while [selected].
class PrefsOptionBox extends StatelessWidget {
  const PrefsOptionBox({required this.child, this.selected = false, super.key});

  final Widget child;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: child,
      ),
    );
  }
}

/// A switch with an icon, a title and an optional explanation, in a box.
class PrefsToggle extends StatelessWidget {
  const PrefsToggle({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;

  /// Null turns the switch off.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PrefsOptionBox(
      selected: value && onChanged != null,
      child: PlatformSwitchListTile(
        value: value,
        onChanged: onChanged,
        secondary: PlatformGlyph(
          icon,
          color: value && onChanged != null
              ? colors.primary
              : colors.onSurfaceVariant,
        ),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
      ),
    );
  }
}

/// A radio option with an icon, a title and an explanation, in a box. It
/// belongs in a [RadioGroup].
class PrefsRadio<T> extends StatelessWidget {
  const PrefsRadio({
    required this.icon,
    required this.value,
    required this.selected,
    required this.title,
    this.subtitle,
    this.enabled = true,
    super.key,
  });

  final IconData icon;
  final T value;
  final bool selected;
  final String title;
  final String? subtitle;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PrefsOptionBox(
      selected: selected && enabled,
      child: PlatformRadioListTile<T>(
        value: value,
        enabled: enabled,
        selected: selected,
        secondary: PlatformGlyph(
          icon,
          color: selected && enabled ? colors.primary : colors.onSurfaceVariant,
        ),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
      ),
    );
  }
}
