import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

/// Asks whether to remove every track from the library; [onAnswer] gets
/// true to clear it. The files on disk are not touched, and when the
/// library watches folders, their tracks come back when those folders are
/// next scanned, which [watchFolders] says whether to mention.
class ClearLibraryPage extends StatelessWidget {
  const ClearLibraryPage({
    required this.watchFolders,
    required this.onAnswer,
    super.key,
  });

  /// Whether the library watches folders, whose tracks are added again
  /// when those folders are next scanned.
  final bool watchFolders;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(localizations.mlClearLibraryConfirm),
          if (watchFolders) ...[
            const SizedBox(height: 8),
            Text(localizations.mlClearLibraryConfirmWatchFolders),
          ],
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => onAnswer(false),
                child: Text(localizations.cancel),
              ),
              const SizedBox(width: 8),
              FilledButton(
                autofocus: true,
                onPressed: () => onAnswer(true),
                child: Text(localizations.mlClearLibrary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
