import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_vis/amped_vis.dart";
import "package:material_ui/material_ui.dart";

import "../generated/visualization_localizations.dart";

/// What a preset says about itself: its name, who made it and what it is.
class VisAbout extends StatelessWidget {
  const VisAbout({required this.preset, super.key});

  final Preset preset;

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [VisualizationLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final localizations = VisualizationLocalizations.of(context);
          final theme = Theme.of(context);
          return PlatformSelectionArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                Text(preset.name, style: theme.textTheme.titleMedium),
                if (preset.author case final author? when author.isNotEmpty)
                  Text(
                    localizations.visPresetAuthor(author),
                    style: theme.textTheme.bodySmall,
                  ),
                if (preset.description case final description?
                    when description.isNotEmpty)
                  Text(description),
              ],
            ),
          );
        },
      ),
    );
  }
}
