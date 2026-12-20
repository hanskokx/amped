import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The tabs of the open files: a tab shows its file's name, a mark when it has
/// changes that are not saved, and a button that closes it.
class SkinTabStrip extends StatelessWidget {
  const SkinTabStrip({
    required this.paths,
    required this.activePath,
    required this.isDirty,
    required this.onActivate,
    required this.onClose,
    super.key,
  });

  final List<String> paths;
  final String? activePath;
  final bool Function(String path) isDirty;
  final ValueChanged<String> onActivate;
  final ValueChanged<String> onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final path in paths)
            _Tab(
              name: path.split("/").last,
              selected: path == activePath,
              dirty: isDirty(path),
              onTap: () => onActivate(path),
              onClose: () => onClose(path),
            ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.name,
    required this.selected,
    required this.dirty,
    required this.onTap,
    required this.onClose,
  });

  final String name;
  final bool selected;
  final bool dirty;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = SkinStudioLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(left: 12, right: 4),
        decoration: BoxDecoration(
          color: selected ? theme.colorScheme.surface : null,
          border: Border(
            top: BorderSide(
              width: 2,
              color: selected ? theme.colorScheme.primary : Colors.transparent,
            ),
          ),
        ),
        child: Row(
          children: [
            Text(name),
            if (dirty)
              Tooltip(
                message: l10n.skinStudioUnsaved,
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(
                    Icons.circle,
                    size: 8,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            IconButton(
              tooltip: l10n.skinStudioCloseTab(name),
              icon: const Icon(Icons.close, size: 14),
              visualDensity: VisualDensity.compact,
              onPressed: onClose,
            ),
          ],
        ),
      ),
    );
  }
}
