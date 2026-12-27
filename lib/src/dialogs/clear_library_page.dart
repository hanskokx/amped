import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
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
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Clearing is destructive: the emblem wears the error colour.
          DialogHero(
            icon: Icons.delete_sweep_outlined,
            foreground: scheme.error,
          ),
          const SizedBox(height: 16),
          Text(
            localizations.mlClearLibraryConfirm,
            textAlign: TextAlign.center,
          ),
          if (watchFolders) ...[
            const SizedBox(height: 8),
            Text(
              localizations.mlClearLibraryConfirmWatchFolders,
              textAlign: TextAlign.center,
            ),
          ],
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PlatformTextButton(
                onPressed: () => onAnswer(false),
                child: Text(localizations.cancel),
              ),
              const SizedBox(width: 8),
              PlatformFilledButton(
                autofocus: true,
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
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
