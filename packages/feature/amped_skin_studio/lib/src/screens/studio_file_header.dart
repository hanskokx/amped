import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The line under the tabs: what can be done with the file shown, and what
/// was last said about it.
class StudioFileHeader extends StatelessWidget {
  const StudioFileHeader({
    required this.status,
    this.onDismiss,
    this.onRun,
    this.running = false,
    this.onCompile,
    this.onFormat,
    this.onWrap,
    this.wrap = false,
    super.key,
  });

  final String? status;

  /// Takes the [status] away; null where there is none to take.
  final VoidCallback? onDismiss;

  /// Runs the script shown, or ends the run; null where there is neither.
  final VoidCallback? onRun;
  final bool running;

  /// Null where the file is not a script.
  final VoidCallback? onCompile;
  final VoidCallback? onFormat;

  /// Turns line wrapping on or off; null where the file is not text.
  final VoidCallback? onWrap;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        spacing: 8,
        children: [
          if (onRun != null)
            StudioButton(
              label: running ? l10n.skinStudioStopRun : l10n.skinStudioRun,
              icon: running ? StudioIcon.stop : StudioIcon.play,
              compact: true,
              onPressed: onRun,
            ),
          if (onCompile != null)
            StudioButton(
              label: l10n.skinStudioCompile,
              icon: StudioIcon.check,
              compact: true,
              onPressed: onCompile,
            ),
          if (onFormat != null)
            StudioButton(
              label: l10n.skinStudioFormat,
              icon: StudioIcon.format,
              compact: true,
              onPressed: onFormat,
            ),
          if (onWrap != null)
            StudioButton(
              label: l10n.skinStudioWrapLines,
              pressed: wrap,
              compact: true,
              onPressed: onWrap,
            ),
          Expanded(
            child: Text(
              status ?? "",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AmpedText.rem(0.8, color: context.amped.muted),
            ),
          ),
          if (onDismiss != null)
            PlatformIconButton(
              tooltip: l10n.skinStudioDismiss,
              icon: const PlatformGlyph(Icons.close, size: 14),
              onPressed: onDismiss,
            ),
        ],
      ),
    );
  }
}
