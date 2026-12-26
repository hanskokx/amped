import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// Says that the skin [name], which was just picked, could not be loaded.
/// With [onReportBug] the dialog offers to report it.
Future<void> showSkinLoadFailed(
  BuildContext context,
  String name, {
  VoidCallback? onReportBug,
}) {
  final localizations = AppLocalizations.of(context);
  return showPlatformDialog<void>(
    context: context,
    builder: (context) => PlatformDialog(
      content: Text(localizations.skinLoadFailed(name)),
      actions: [
        if (onReportBug != null)
          PlatformDialogButton(
            onPressed: () {
              Navigator.of(context).pop();
              onReportBug();
            },
            child: Text(localizations.aboutReportBug),
          ),
        PlatformDialogButton(
          primary: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(localizations.ok),
        ),
      ],
    ),
  );
}
