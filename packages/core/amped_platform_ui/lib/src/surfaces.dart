import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";
import "package:yaru/widgets.dart";

import "icons.dart";
import "platform_look.dart";

/// The surface a group of settings sits on.
class PlatformPanel extends StatelessWidget {
  const PlatformPanel({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => switch (PlatformLookScope.of(context)) {
    PlatformLook.amped => Card(margin: EdgeInsets.zero, child: child),
    PlatformLook.material => Card.filled(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: child,
    ),
    PlatformLook.drawnGlass => GlassContainer.card(
      padding: EdgeInsets.zero,
      useOwnLayer: true,
      child: Material(type: MaterialType.transparency, child: child),
    ),
    PlatformLook.fluent => fluent.Card(
      padding: EdgeInsets.zero,
      child: child,
    ),
    PlatformLook.yaru => YaruBorderContainer(
      child: Material(type: MaterialType.transparency, child: child),
    ),
  };
}

/// One page in a [PlatformSidebar].
class PlatformSidebarEntry {
  const PlatformSidebarEntry({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.depth = 0,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  /// How far below the top level the page sits.
  final int depth;
}

/// A tree of pages down the side of a window.
class PlatformSidebar extends StatelessWidget {
  const PlatformSidebar({required this.entries, super.key});

  final List<PlatformSidebarEntry> entries;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final list = ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      children: [for (final entry in entries) _SidebarRow(entry)],
    );
    if (look != PlatformLook.drawnGlass) return list;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: GlassContainer.card(
        padding: EdgeInsets.zero,
        useOwnLayer: true,
        child: Material(type: MaterialType.transparency, child: list),
      ),
    );
  }
}

class _SidebarRow extends StatelessWidget {
  const _SidebarRow(this.entry);

  final PlatformSidebarEntry entry;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final inset = 12.0 + entry.depth * 16;
    final icon = entry.icon;
    final leading = icon == null
        ? null
        : Icon(platformIconFor(icon, look), size: 18);
    final title = Text(entry.label);
    return switch (look) {
      PlatformLook.fluent => Padding(
        padding: EdgeInsets.only(left: entry.depth * 16.0),
        child: fluent.ListTile.selectable(
          selected: entry.selected,
          onSelectionChange: (_) => entry.onTap(),
          leading: leading,
          title: title,
        ),
      ),
      PlatformLook.yaru => Padding(
        padding: EdgeInsets.only(left: entry.depth * 16.0),
        child: YaruMasterTile(
          selected: entry.selected,
          onTap: entry.onTap,
          leading: leading,
          title: title,
        ),
      ),
      PlatformLook.amped ||
      PlatformLook.material ||
      PlatformLook.drawnGlass => ListTile(
        dense: true,
        visualDensity: look == PlatformLook.material
            ? VisualDensity.standard
            : null,
        shape: look == PlatformLook.material
            ? const StadiumBorder()
            : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  look == PlatformLook.drawnGlass ? 12 : 8,
                ),
              ),
        selected: entry.selected,
        selectedTileColor: look == PlatformLook.material
            ? colors.secondaryContainer
            : null,
        contentPadding: EdgeInsets.only(left: inset, right: 8),
        leading: leading,
        horizontalTitleGap: 8,
        minLeadingWidth: 18,
        title: title,
        onTap: entry.onTap,
      ),
    };
  }
}
