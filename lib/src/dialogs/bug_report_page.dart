import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// Tells where the log went after Report a bug in the Help menu: [opened]
/// is whether the issue page opened; either way the log is on the clipboard.
class BugReportPage extends StatelessWidget {
  const BugReportPage({
    required this.opened,
    required this.onClose,
    super.key,
  });

  final bool opened;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Text(
                opened
                    ? localizations.aboutReportBugNote
                    : localizations.aboutReportBugFailed,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: PlatformFilledButton(
              autofocus: true,
              onPressed: onClose,
              child: Text(localizations.ok),
            ),
          ),
        ],
      ),
    );
  }
}
