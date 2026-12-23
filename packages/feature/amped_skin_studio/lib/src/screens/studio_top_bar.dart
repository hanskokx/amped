import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The bar across the top: the skin, what is done with the whole of it, and
/// preview and export at the far end. Nothing about the file shown.
class StudioTopBar extends StatelessWidget {
  const StudioTopBar({
    required this.kind,
    required this.name,
    required this.previewing,
    required this.onStartPage,
    required this.onNew,
    required this.onOpen,
    required this.onOpenFolder,
    required this.onSave,
    required this.onSwitchKind,
    required this.onPreview,
    required this.onPreviewPane,
    required this.onCommands,
    required this.onExport,
    super.key,
  });

  final SkinKind kind;
  final String name;
  final bool previewing;
  final VoidCallback onStartPage;
  final ValueChanged<SkinKind> onNew;
  final VoidCallback onOpen;
  final VoidCallback onOpenFolder;
  final VoidCallback onSave;
  final VoidCallback onSwitchKind;
  final VoidCallback onPreview;
  final VoidCallback onPreviewPane;
  final VoidCallback onCommands;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    // As wide as the window, so the far group reaches its end.
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        // The far group goes to a second line where the window is narrow.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                IconButton(
                  tooltip: l10n.skinStudioStartPage,
                  icon: const Icon(Icons.home_outlined),
                  onPressed: onStartPage,
                ),
                Text(name, style: AmpedText.rem(1, weight: FontWeight.w700)),
                Text(
                  kind == SkinKind.classic
                      ? l10n.skinStudioKindClassic
                      : l10n.skinStudioKindModern,
                  style: AmpedText.rem(0.8, color: AmpedColors.muted),
                ),
                const SizedBox(width: 4),
                MenuAnchor(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: () => onNew(SkinKind.classic),
                      child: Text(l10n.skinStudioKindClassic),
                    ),
                    MenuItemButton(
                      onPressed: () => onNew(SkinKind.modern),
                      child: Text(l10n.skinStudioKindModern),
                    ),
                  ],
                  builder: (context, menu, _) => StudioButton(
                    label: l10n.skinStudioNew,
                    onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                  ),
                ),
                MenuAnchor(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: onOpen,
                      child: Text(l10n.skinStudioOpenFile),
                    ),
                    MenuItemButton(
                      onPressed: onOpenFolder,
                      child: Text(l10n.skinStudioOpenFolder),
                    ),
                  ],
                  builder: (context, menu, _) => StudioButton(
                    label: l10n.skinStudioOpen,
                    onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                  ),
                ),
                StudioButton(label: l10n.skinStudioSave, onPressed: onSave),
                IconButton(
                  tooltip: kind == SkinKind.classic
                      ? l10n.skinStudioToModern
                      : l10n.skinStudioToClassic,
                  icon: const Icon(Icons.swap_horiz),
                  onPressed: onSwitchKind,
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                IconButton(
                  tooltip: l10n.skinStudioCommands,
                  icon: const Icon(Icons.terminal),
                  onPressed: onCommands,
                ),
                IconButton(
                  tooltip: l10n.skinStudioPreviewPane,
                  icon: const Icon(Icons.preview_outlined),
                  onPressed: onPreviewPane,
                ),
                StudioButton(
                  label: previewing
                      ? l10n.skinStudioStopPreview
                      : l10n.skinStudioPreview,
                  pressed: previewing,
                  onPressed: onPreview,
                ),
                StudioButton(label: l10n.skinStudioExport, onPressed: onExport),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
