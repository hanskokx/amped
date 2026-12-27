import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../controller/skin_studio_controller.dart";
import "../generated/skin_studio_localizations.dart";

/// Where a name is used, one line each. A tap goes there.
class ReferencesPanel extends StatelessWidget {
  const ReferencesPanel({
    required this.references,
    required this.onGoTo,
    required this.onClose,
    super.key,
  });

  final List<SkinReference> references;
  final void Function(String path, int line, int column) onGoTo;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 4, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.skinStudioReferenceCount(references.length),
                  style: theme.textTheme.labelLarge,
                ),
              ),
              PlatformIconButton(
                tooltip: l10n.skinStudioCloseReferences,
                iconSize: 16,
                icon: const PlatformGlyph(Icons.close),
                onPressed: onClose,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: references.length,
            itemExtent: 22,
            itemBuilder: (context, i) {
              final at = references[i];
              return PlatformInkWell(
                onTap: () => onGoTo(at.path, at.line, at.column),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    "${l10n.skinStudioProblemPlace(at.path.split("/").last, at.line)}  ${at.text}",
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
