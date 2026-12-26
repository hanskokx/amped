import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart";
import "package:amped_skin_project/amped_skin_project.dart";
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

  // A menu under the button of [context], of what [items] do.
  Future<void> _menu(
    BuildContext context,
    SkinStudioLocalizations l10n,
    List<(String, IconData, VoidCallback)> items,
  ) async {
    final box = context.findRenderObject()! as RenderBox;
    final chosen = await showStudioMenu<VoidCallback>(
      context: context,
      at: box.localToGlobal(Offset(0, box.size.height + 2)),
      barrierLabel: l10n.skinStudioClose,
      entries: [
        for (final (label, icon, run) in items)
          StudioMenuEntry(value: run, label: label, iconData: icon),
      ],
    );
    chosen?.call();
  }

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
                PlatformIconButton(
                  tooltip: l10n.skinStudioStartPage,
                  icon: const PlatformGlyph(Icons.home_outlined),
                  onPressed: onStartPage,
                ),
                Text(
                  name,
                  style: AmpedText.rem(
                    1,
                    weight: FontWeight.w700,
                    color: context.amped.text,
                  ),
                ),
                Text(
                  kind == SkinKind.classic
                      ? l10n.skinStudioKindClassic
                      : l10n.skinStudioKindModern,
                  style: AmpedText.rem(0.8, color: context.amped.muted),
                ),
                const SizedBox(width: 4),
                Builder(
                  builder: (context) => StudioButton(
                    label: l10n.skinStudioNew,
                    onPressed: () => _menu(context, l10n, [
                      (
                        l10n.skinStudioKindClassic,
                        Icons.web_asset,
                        () => onNew(SkinKind.classic),
                      ),
                      (
                        l10n.skinStudioKindModern,
                        Icons.auto_awesome_outlined,
                        () => onNew(SkinKind.modern),
                      ),
                    ]),
                  ),
                ),
                Builder(
                  builder: (context) => StudioButton(
                    label: l10n.skinStudioOpen,
                    onPressed: () => _menu(context, l10n, [
                      (
                        l10n.skinStudioOpenFile,
                        Icons.insert_drive_file_outlined,
                        onOpen,
                      ),
                      (
                        l10n.skinStudioOpenFolder,
                        Icons.folder_outlined,
                        onOpenFolder,
                      ),
                    ]),
                  ),
                ),
                StudioButton(label: l10n.skinStudioSave, onPressed: onSave),
                PlatformIconButton(
                  tooltip: kind == SkinKind.classic
                      ? l10n.skinStudioToModern
                      : l10n.skinStudioToClassic,
                  icon: const PlatformGlyph(Icons.swap_horiz),
                  onPressed: onSwitchKind,
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                PlatformIconButton(
                  tooltip: l10n.skinStudioCommands,
                  icon: const PlatformGlyph(Icons.keyboard_command_key),
                  onPressed: onCommands,
                ),
                PlatformIconButton(
                  tooltip: l10n.skinStudioPreviewPane,
                  icon: const PlatformGlyph(Icons.preview_outlined),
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
