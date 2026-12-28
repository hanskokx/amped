import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../controller/skin_studio_controller.dart";
import "../generated/skin_studio_localizations.dart";

/// The row under the menu bar: the skin, and preview and export at the far end.
class StudioSlimRow extends StatelessWidget {
  const StudioSlimRow({
    required this.kind,
    required this.name,
    required this.previewing,
    required this.exportState,
    required this.onPreview,
    required this.onExport,
    super.key,
  });

  final SkinKind kind;
  final String name;
  final bool previewing;
  final ExportState exportState;
  final VoidCallback onPreview;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final note = switch (exportState) {
      ExportState.never => l10n.skinStudioNotExported,
      ExportState.changed => l10n.skinStudioChangedSinceExport,
      ExportState.current => null,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        spacing: 8,
        children: [
          // The name is cut short before anything at the far end is.
          Expanded(
            child: Row(
              spacing: 8,
              children: [
                Flexible(
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: AmpedText.rem(
                      1,
                      weight: FontWeight.w700,
                      color: context.amped.text,
                    ),
                  ),
                ),
                Text(
                  kind == SkinKind.classic
                      ? l10n.skinStudioKindClassic
                      : l10n.skinStudioKindModern,
                  style: AmpedText.rem(0.8, color: context.amped.muted),
                ),
              ],
            ),
          ),
          // Before the buttons, which stay where they are as it comes and goes.
          if (note != null)
            ExcludeSemantics(
              child: Text(
                note,
                style: AmpedText.rem(0.8, color: context.amped.accentSoft),
              ),
            ),
          StudioButton(
            label: previewing
                ? l10n.skinStudioStopPreview
                : l10n.skinStudioPreview,
            pressed: previewing,
            onPressed: onPreview,
          ),
          PlatformTooltip(
            message: l10n.skinStudioExportHint,
            child: StudioButton(
              label: l10n.skinStudioExport,
              semanticLabel: note == null
                  ? null
                  : "${l10n.skinStudioExport}, $note",
              primary: note != null,
              onPressed: onExport,
            ),
          ),
        ],
      ),
    );
  }
}
