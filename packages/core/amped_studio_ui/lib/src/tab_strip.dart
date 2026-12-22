import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

/// One tab of a [StudioTabStrip].
class StudioTab {
  const StudioTab({
    required this.id,
    required this.title,
    this.unsaved = false,
  });

  /// What [StudioTabStrip.onActivate] and [StudioTabStrip.onClose] report.
  final String id;
  final String title;

  /// Whether the tab shows the mark for changes that are not saved.
  final bool unsaved;
}

/// A strip of tabs: each shows its title, a mark when it has changes that are
/// not saved, and a button that closes it.
class StudioTabStrip extends StatelessWidget {
  const StudioTabStrip({
    required this.tabs,
    required this.activeId,
    required this.onActivate,
    required this.onClose,
    required this.unsavedLabel,
    required this.closeLabel,
    this.markedIds = const {},
    this.onMark,
    super.key,
  });

  final List<StudioTab> tabs;
  final String? activeId;
  final ValueChanged<String> onActivate;
  final ValueChanged<String> onClose;

  /// The tabs picked beside the active one.
  final Set<String> markedIds;

  /// Says a tab was clicked with Shift, Ctrl or Cmd held; without it such a
  /// click is a plain one.
  final ValueChanged<String>? onMark;

  /// The tooltip of the mark on a tab with unsaved changes.
  final String unsavedLabel;

  /// The tooltip of a tab's close button, given the tab's title.
  final String Function(String title) closeLabel;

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
          for (final tab in tabs)
            _Tab(
              tab: tab,
              selected: tab.id == activeId,
              unsavedLabel: unsavedLabel,
              closeLabel: closeLabel(tab.title),
              marked: markedIds.contains(tab.id),
              onTap: () {
                final keys = HardwareKeyboard.instance;
                final picking =
                    keys.isShiftPressed ||
                    keys.isControlPressed ||
                    keys.isMetaPressed;
                final mark = picking ? onMark : null;
                (mark ?? onActivate)(tab.id);
              },
              onClose: () => onClose(tab.id),
            ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.tab,
    required this.selected,
    required this.marked,
    required this.unsavedLabel,
    required this.closeLabel,
    required this.onTap,
    required this.onClose,
  });

  final StudioTab tab;
  final bool selected;
  final bool marked;
  final String unsavedLabel;
  final String closeLabel;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(left: 12, right: 4),
        decoration: BoxDecoration(
          color: selected || marked ? theme.colorScheme.surface : null,
          border: Border(
            top: BorderSide(
              width: 2,
              color: selected
                  ? theme.colorScheme.primary
                  : marked
                  ? theme.colorScheme.secondary
                  : Colors.transparent,
            ),
          ),
        ),
        child: Row(
          children: [
            Text(tab.title),
            if (tab.unsaved)
              Tooltip(
                message: unsavedLabel,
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
              tooltip: closeLabel,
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
