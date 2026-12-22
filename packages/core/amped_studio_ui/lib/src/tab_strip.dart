import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

/// One tab of a [StudioTabStrip].
class StudioTab {
  const StudioTab({
    required this.id,
    required this.title,
    this.unsaved = false,
    this.preview = false,
    this.error = false,
  });

  /// What [StudioTabStrip.onActivate] and [StudioTabStrip.onClose] report.
  final String id;
  final String title;

  /// Whether the tab shows the mark for changes that are not saved.
  final bool unsaved;

  /// Whether the tab is one that the next file looked at replaces; its title
  /// is in italics.
  final bool preview;

  /// Whether the tab shows the mark for a file with errors.
  final bool error;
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
    this.onMove,
    this.errorLabel = "",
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

  /// Says the tab `id` was dragged onto the tab `onto`, whose place it takes;
  /// without it tabs are not dragged.
  final void Function(String id, String onto)? onMove;

  /// The tooltip of the mark on a tab with errors.
  final String errorLabel;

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
            _Draggable(
              id: tab.id,
              title: tab.title,
              onMove: onMove,
              child: _Tab(
                tab: tab,
                errorLabel: errorLabel,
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
            ),
        ],
      ),
    );
  }
}

/// A tab that can be dragged onto another one.
class _Draggable extends StatelessWidget {
  const _Draggable({
    required this.id,
    required this.title,
    required this.onMove,
    required this.child,
  });

  final String id;
  final String title;
  final void Function(String id, String onto)? onMove;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final move = onMove;
    if (move == null) return child;
    final theme = Theme.of(context);
    return DragTarget<String>(
      onWillAcceptWithDetails: (drag) => drag.data != id,
      onAcceptWithDetails: (drag) => move(drag.data, id),
      builder: (context, over, _) => Draggable<String>(
        data: id,
        axis: Axis.horizontal,
        feedback: Material(
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(title, style: theme.textTheme.bodyMedium),
          ),
        ),
        child: ColoredBox(
          color: over.isEmpty
              ? Colors.transparent
              : theme.colorScheme.primaryContainer,
          child: child,
        ),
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
    required this.errorLabel,
  });

  final StudioTab tab;
  final String errorLabel;
  final bool selected;
  final bool marked;
  final String unsavedLabel;
  final String closeLabel;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      // A middle click closes the tab.
      onTertiaryTapUp: (_) => onClose(),
      child: InkWell(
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
              Text(
                tab.title,
                style: tab.preview
                    ? const TextStyle(fontStyle: FontStyle.italic)
                    : null,
              ),
              if (tab.error)
                Tooltip(
                  message: errorLabel,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.error,
                      size: 12,
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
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
      ),
    );
  }
}
