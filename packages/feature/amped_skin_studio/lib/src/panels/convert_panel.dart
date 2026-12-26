import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// What is shown before a skin changes kind: what the conversion would drop,
/// or why there can be none.
class ConvertPanel extends StatelessWidget {
  const ConvertPanel({
    required this.result,
    required this.onConvert,
    required this.onClose,
    super.key,
  });

  final ConversionResult result;
  final ValueChanged<SkinProject> onConvert;
  final VoidCallback onClose;

  /// The words for a reason a conversion is refused.
  static String reason(
    SkinStudioLocalizations l10n,
    ConversionBlockerCode code,
  ) => switch (code) {
    ConversionBlockerCode.wrongKind => l10n.skinStudioBlockerWrongKind,
    ConversionBlockerCode.noSkinXml => l10n.skinStudioBlockerNoSkinXml,
    ConversionBlockerCode.scriptsPresent => l10n.skinStudioBlockerScripts,
    ConversionBlockerCode.missingFile => l10n.skinStudioBlockerMissingFile,
    ConversionBlockerCode.unsupportedElement => l10n.skinStudioBlockerElement,
    ConversionBlockerCode.unsupportedAttribute =>
      l10n.skinStudioBlockerAttribute,
    ConversionBlockerCode.unknownWindow => l10n.skinStudioBlockerUnknownWindow,
    ConversionBlockerCode.duplicateWindow =>
      l10n.skinStudioBlockerDuplicateWindow,
    ConversionBlockerCode.missingMainWindow =>
      l10n.skinStudioBlockerNoMainWindow,
    ConversionBlockerCode.extraLayout => l10n.skinStudioBlockerExtraLayout,
    ConversionBlockerCode.wrongWindowSize => l10n.skinStudioBlockerWindowSize,
    ConversionBlockerCode.unknownBitmap ||
    ConversionBlockerCode.bitmapMismatch => l10n.skinStudioBlockerBitmap,
    ConversionBlockerCode.ambiguousSheet =>
      l10n.skinStudioBlockerAmbiguousSheet,
    ConversionBlockerCode.unexpectedElement ||
    ConversionBlockerCode.elementMismatch => l10n.skinStudioBlockerMismatch,
    ConversionBlockerCode.missingElement =>
      l10n.skinStudioBlockerMissingElement,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final (title, lines, project) = switch (result) {
      ConversionDone(:final project, :final report) => (
        l10n.skinStudioConvertTitle,
        [
          l10n.skinStudioConvertKeeps,
          l10n.skinStudioReportKept(report.kept.length),
          l10n.skinStudioReportGenerated(report.generated.length),
          l10n.skinStudioReportDropped(report.dropped.length),
          for (final entry in report.dropped) entry.path,
        ],
        project,
      ),
      ConversionRefused(:final blockers) => (
        l10n.skinStudioConvertRefused,
        [
          for (final b in blockers)
            l10n.skinStudioBlocker(b.path, reason(l10n, b.code)),
        ],
        null,
      ),
    };
    return Container(
      color: theme.colorScheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      constraints: const BoxConstraints(maxHeight: 220),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [for (final line in lines) Text(line)],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (project != null)
                PlatformTextButton(
                  onPressed: () => onConvert(project),
                  child: Text(l10n.skinStudioConvert),
                ),
              PlatformTextButton(
                onPressed: onClose,
                child: Text(
                  project == null
                      ? l10n.skinStudioClose
                      : l10n.skinStudioCancel,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
