import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

/// What a menu entry shows besides its label: under it a chip, then a
/// description, and at its end a share button, where it can be shared, and a cog.
/// A line sets them apart: they leave the menu open, while the rest of the
/// entry picks it.
typedef TouchMenuDetail = ({
  String? chip,
  String? description,
  ({String label, VoidCallback onPressed})? share,
  String settingsLabel,
  VoidCallback onSettings,
});

/// A run of a menu's entries under a heading, which a tap folds away and
/// brings back.
typedef TouchMenuSection = ({
  String id,
  String title,
  List<NativeMenuItem> items,
});

/// What a menu lists, and what goes with its entries.
typedef TouchMenuContent = ({
  List<NativeMenuItem> items,
  Map<NativeMenuItem, TouchMenuDetail> details,
  List<TouchMenuSection> sections,
});

/// The entries of [items] a touch menu shows: those that do something, with
/// no separator first, last or doubled. The desktop menus show what has no
/// feature behind it yet as disabled; a phone has no room for that.
List<NativeMenuItem> touchMenuItems(List<NativeMenuItem> items) {
  final shown = <NativeMenuItem>[];
  for (final item in items) {
    if (item.separator) {
      if (shown.isNotEmpty && !shown.last.separator) shown.add(item);
    } else if (item.enabled &&
        (item.onSelected != null || touchMenuItems(item.children).isNotEmpty)) {
      shown.add(item);
    }
  }
  if (shown.isNotEmpty && shown.last.separator) shown.removeLast();
  return shown;
}

/// An entry drawn as a picture of its own, which calls [pick] when pressed.
typedef TouchMenuFace = Widget Function(VoidCallback pick);

/// Shows a classic popup menu as a bottom sheet. A submenu replaces the
/// sheet with its own. Completes when the menu is gone. A long menu fills the
/// screen and its list only scrolls, so a handle at the top closes it.
///
/// With [colors], a skin's list colors, the sheet wears them.
///
/// [details] are by entry, as two can have one label.
///
/// Each of [sections] gets its heading before its first entry. Those whose
/// ids are in [folded] start folded; [onFold] hears when one is folded or
/// unfolded, by which time [folded] says which.
///
/// A menu that can change while it shows, as when a page opened from it
/// removes an entry, takes [changes] to hear of it and [latest] for what it
/// then lists.
///
/// With [icons], by label, each entry leads with its own and a checked one is
/// ticked at its end; without, the tick leads. The entries whose labels are in
/// [pages] open a page, and end in a chevron, as a submenu's do.
///
/// A [header] stands in the place of the [title], for a menu of something
/// with a picture, as an album.
///
/// An entry whose label is in [faces] is drawn as that, centered, in place of
/// its text.
///
/// An entry with a widget in [previews] ends in it, as a picture of what it
/// picks.
Future<void> showTouchMenu(
  BuildContext context,
  List<NativeMenuItem> items, {
  Map<String, IconData> icons = const {},
  Set<String> pages = const {},
  Map<NativeMenuItem, TouchMenuDetail> details = const {},
  Map<NativeMenuItem, Widget> previews = const {},
  Map<String, TouchMenuFace> faces = const {},
  List<TouchMenuSection> sections = const [],
  Set<String>? folded,
  VoidCallback? onFold,
  Listenable? changes,
  TouchMenuContent Function()? latest,
  ({Color background, Color text})? colors,
  String? title,
  Widget? header,
}) async {
  final closed = folded ?? <String>{};
  // On glass the skin's text color could not be read: the look has its own.
  final tint = platformSheetLook == PlatformLook.drawnGlass ? null : colors;
  final chosen = await showPlatformSheet<NativeMenuItem>(
    context: context,
    backgroundColor: tint?.background,
    builder: (context) => ListTileTheme.merge(
      textColor: tint?.text,
      iconColor: tint?.text,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _DragHandle(color: tint?.text),
            // What the menu is of, where a line of text doesn't say it.
            if (header != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: header,
              )
            else if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tint?.text,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
            if (header != null || title != null)
              const PlatformDivider(height: 1, indent: 16, endIndent: 16),
            Flexible(
              child: ListenableBuilder(
                listenable: changes ?? const AlwaysStoppedAnimation<double>(0),
                builder: (context, _) {
                  final content =
                      latest?.call() ??
                      (items: items, details: details, sections: sections);
                  return StatefulBuilder(
                    builder: (context, setState) => ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 8),
                      children: [
                        for (final item in touchMenuItems(content.items)) ...[
                          if (_headed(content.sections, item)
                              case final section?)
                            _SectionHeading(
                              title: section.title,
                              folded: closed.contains(section.id),
                              onTap: () {
                                setState(() {
                                  if (!closed.remove(section.id)) {
                                    closed.add(section.id);
                                  }
                                });
                                onFold?.call();
                              },
                            ),
                          if (_folded(content.sections, closed, item))
                            const SizedBox.shrink()
                          else if (item.separator)
                            const PlatformDivider(height: 8)
                          else if (faces[item.label] case final face?)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Center(
                                child: face(
                                  () => Navigator.of(context).pop(item),
                                ),
                              ),
                            )
                          else
                            PlatformListTile(
                              dense: true,
                              leading: icons[item.label] != null
                                  ? Icon(
                                      platformIconFor(
                                        icons[item.label]!,
                                        PlatformLookScope.of(context),
                                      ),
                                    )
                                  : item.checked
                                  ? const Icon(Icons.check)
                                  // Some of what is picked has it.
                                  : item.mixed
                                  ? const Icon(Icons.remove)
                                  : const SizedBox(width: 24),
                              title: switch (content.details[item]?.chip) {
                                final chip? => Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: 4,
                                  children: [
                                    Text(item.label),
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 2),
                                      child: _Chip(chip),
                                    ),
                                  ],
                                ),
                                // Beside a preview the name keeps to one line, as a long one
                                // would else push the rows apart.
                                null when previews.containsKey(item) => Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                null => Text(item.label),
                              },
                              subtitle:
                                  switch (content.details[item]?.description) {
                                    final description? => Text(
                                      description,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    null => null,
                                  },
                              trailing:
                                  item.children.isNotEmpty ||
                                      pages.contains(item.label)
                                  ? const Icon(Icons.chevron_right)
                                  : item.checked && icons[item.label] != null
                                  ? const Icon(Icons.check)
                                  : switch (content.details[item]) {
                                      final detail? => _EntryButtons(detail),
                                      null => previews[item],
                                    },
                              onTap: () => Navigator.of(context).pop(item),
                            ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (chosen == null) return;
  if (chosen.children.isEmpty) {
    chosen.onSelected?.call();
  } else if (context.mounted) {
    await showTouchMenu(
      context,
      chosen.children,
      icons: icons,
      colors: colors,
    );
  }
}

/// The section that [item] is the first entry of, if any.
TouchMenuSection? _headed(
  List<TouchMenuSection> sections,
  NativeMenuItem item,
) => sections
    .where((section) => identical(section.items.firstOrNull, item))
    .firstOrNull;

/// Whether [item] is out of sight in one of the [closed] sections.
bool _folded(
  List<TouchMenuSection> sections,
  Set<String> closed,
  NativeMenuItem item,
) => sections.any(
  (section) =>
      closed.contains(section.id) &&
      section.items.any((entry) => identical(entry, item)),
);

/// A section's heading, which folds and unfolds it.
class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.folded,
    required this.onTap,
  });

  final String title;
  final bool folded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    expanded: !folded,
    child: PlatformListTile(
      dense: true,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      trailing: Icon(folded ? Icons.expand_more : Icons.expand_less),
      onTap: onTap,
    ),
  );
}

/// The bar a sheet is closed by: dragged down, which the sheet itself sees
/// to as nothing here scrolls, or tapped.
class _DragHandle extends StatelessWidget {
  const _DragHandle({this.color});

  /// The skin's text color, where the sheet wears the skin's colors.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    void close() => Navigator.of(context).pop();
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      onTap: close,
      child: GestureDetector(
        key: const ValueKey("menu-drag-handle"),
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: close,
        child: SizedBox(
          width: double.infinity,
          height: 32,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: (color ?? Theme.of(context).colorScheme.onSurfaceVariant)
                    .withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
              child: const SizedBox(width: 36, height: 4),
            ),
          ),
        ),
      ),
    );
  }
}

/// A few words in a small colored pill, cut short where they don't fit: the
/// desktop preferences' author chip.
class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}

/// An entry's share button and cog, behind a vertical line.
class _EntryButtons extends StatelessWidget {
  const _EntryButtons(this.detail);

  final TouchMenuDetail detail;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(height: 32, child: VerticalDivider(width: 9)),
      if (detail.share case final share?)
        IconButton(
          icon: const Icon(Icons.share),
          tooltip: share.label,
          onPressed: share.onPressed,
        ),
      IconButton(
        icon: const Icon(Icons.settings),
        tooltip: detail.settingsLabel,
        onPressed: detail.onSettings,
      ),
    ],
  );
}
