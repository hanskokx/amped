import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The line under the tabs: what can be done with the file shown, what was
/// last said about it, and the panes.
class StudioFileHeader extends StatelessWidget {
  const StudioFileHeader({
    required this.status,
    required this.split,
    required this.canSplit,
    required this.onSplit,
    required this.onToggleGraphics,
    this.onCompile,
    this.onFormat,
    super.key,
  });

  final String? status;
  final Axis? split;
  final bool canSplit;
  final ValueChanged<Axis?> onSplit;
  final VoidCallback onToggleGraphics;

  /// Null where the file is not a script.
  final VoidCallback? onCompile;
  final VoidCallback? onFormat;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        spacing: 8,
        children: [
          if (onCompile != null)
            StudioButton(
              label: l10n.skinStudioCompile,
              compact: true,
              onPressed: onCompile,
            ),
          if (onFormat != null)
            StudioButton(
              label: l10n.skinStudioFormat,
              compact: true,
              onPressed: onFormat,
            ),
          Expanded(
            child: Text(
              status ?? "",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AmpedText.rem(0.8, color: AmpedColors.muted),
            ),
          ),
          IconButton(
            tooltip: l10n.skinStudioToggleGraphics,
            icon: const Icon(Icons.brush_outlined, size: 18),
            onPressed: onToggleGraphics,
          ),
          for (final (axis, label, icon) in [
            (
              Axis.horizontal,
              l10n.skinStudioSplitRight,
              Icons.vertical_split_outlined,
            ),
            (
              Axis.vertical,
              l10n.skinStudioSplitDown,
              Icons.horizontal_split_outlined,
            ),
          ])
            IconButton(
              tooltip: split == axis
                  ? l10n.skinStudioUnsplit
                  : canSplit
                  ? label
                  : l10n.skinStudioSplitHint,
              isSelected: split == axis,
              icon: Icon(icon, size: 18),
              onPressed: canSplit
                  ? () => onSplit(split == axis ? null : axis)
                  : null,
            ),
        ],
      ),
    );
  }
}
