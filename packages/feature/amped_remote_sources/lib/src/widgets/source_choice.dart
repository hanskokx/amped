import "package:material_ui/material_ui.dart";

import "source_panel.dart";

/// One kind of source that can be added: a picture, its name and what it
/// brings. Every choice looks the same, whether it is a folder on this device
/// or a server.
class SourceChoice extends StatelessWidget {
  const SourceChoice({
    required this.leading,
    required this.title,
    required this.description,
    required this.onTap,
    super.key,
  });

  /// A plain icon, at the size the choices use.
  SourceChoice.icon({
    required IconData icon,
    required this.title,
    required this.description,
    required this.onTap,
    super.key,
  }) : leading = Icon(icon, size: 32);

  final Widget leading;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SourcePanel(
      onTap: onTap,
      child: ConstrainedBox(
        // The same height whether or not the text wraps.
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.all(12),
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
            ],
          ),
        ),
      ),
    );
  }
}
