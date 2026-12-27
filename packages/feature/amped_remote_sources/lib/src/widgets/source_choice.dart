import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "source_panel.dart";

/// One kind of source that can be added: a picture, its name and what it
/// brings, as a row that leads on. It has a box of its own, unless it is in a
/// [SourceChoiceGroup].
class SourceChoice extends StatelessWidget {
  const SourceChoice({
    required this.leading,
    required this.title,
    required this.description,
    required this.onTap,
    super.key,
  });

  /// A plain icon, in the square the logos sit in.
  SourceChoice.icon({
    required IconData icon,
    required this.title,
    required this.description,
    required this.onTap,
    super.key,
  }) : leading = _IconSquare(icon);

  final Widget leading;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = ConstrainedBox(
      // Room for a finger, whether or not the text wraps.
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: theme.textTheme.titleSmall),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PlatformGlyph(
              Icons.chevron_right,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
    return Semantics(
      button: true,
      child: context.dependOnInheritedWidgetOfExactType<_Grouped>() == null
          ? SourcePanel(onTap: onTap, child: row)
          : PlatformInkWell(onTap: onTap, child: row),
    );
  }
}

/// Kinds of source that belong together: their name, then a row for each in
/// one box.
class SourceChoiceGroup extends StatelessWidget {
  const SourceChoiceGroup({
    required this.title,
    required this.choices,
    super.key,
  });

  final String title;
  final List<Widget> choices;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: context.amped.muted,
            ),
          ),
        ),
      ),
      PlatformCard(
        margin: EdgeInsets.zero,
        child: _Grouped(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, choice) in choices.indexed) ...[
                // It starts where the names do.
                if (index > 0) const PlatformDivider(height: 1, indent: 64),
                choice,
              ],
            ],
          ),
        ),
      ),
    ],
  );
}

class _Grouped extends InheritedWidget {
  const _Grouped({required super.child});

  @override
  bool updateShouldNotify(_Grouped oldWidget) => false;
}

class _IconSquare extends StatelessWidget {
  const _IconSquare(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: PlatformGlyph(icon, size: 22, color: primary),
    );
  }
}
