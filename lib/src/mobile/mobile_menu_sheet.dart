import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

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

/// Shows a classic popup menu as a bottom sheet. A submenu replaces the
/// sheet with its own. Completes when the menu is gone.
///
/// With [colors], a skin's list colors, the sheet wears them.
///
/// With [icons], by label, each entry leads with its own and a checked one is
/// ticked at its end; without, the tick leads. The entries whose labels are in
/// [pages] open a page, and end in a chevron, as a submenu's do.
Future<void> showTouchMenu(
  BuildContext context,
  List<NativeMenuItem> items, {
  Map<String, IconData> icons = const {},
  Set<String> pages = const {},
  ({Color background, Color text})? colors,
}) async {
  final chosen = await showModalBottomSheet<NativeMenuItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors?.background,
    builder: (context) => ListTileTheme.merge(
      textColor: colors?.text,
      iconColor: colors?.text,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          for (final item in touchMenuItems(items))
            if (item.separator)
              const Divider(height: 8)
            else
              ListTile(
                dense: true,
                leading: icons[item.label] != null
                    ? Icon(icons[item.label])
                    : item.checked
                    ? const Icon(Icons.check)
                    // Some of what is picked has it.
                    : item.mixed
                    ? const Icon(Icons.remove)
                    : const SizedBox(width: 24),
                title: Text(item.label),
                trailing: item.children.isNotEmpty || pages.contains(item.label)
                    ? const Icon(Icons.chevron_right)
                    : item.checked && icons[item.label] != null
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.of(context).pop(item),
              ),
        ],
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
