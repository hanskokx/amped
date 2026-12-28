import "package:amped_shared_ui/design.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The row under the menu bar: the skin, and preview and export at the far end.
class StudioSlimRow extends StatelessWidget {
  const StudioSlimRow({
    required this.kind,
    required this.name,
    required this.previewing,
    required this.onPreview,
    required this.onExport,
    super.key,
  });

  final SkinKind kind;
  final String name;
  final bool previewing;
  final VoidCallback onPreview;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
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
    );
  }
}
