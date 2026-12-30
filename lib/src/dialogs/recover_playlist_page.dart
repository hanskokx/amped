import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// Asks whether to bring back the playlist changes that the last run did not
/// save.
class RecoverPlaylistPage extends StatelessWidget {
  /// Tells [onAnswer] true to recover the changes, and false to discard them.
  const RecoverPlaylistPage({required this.onAnswer, super.key});

  /// Called with the answer. Closing the window gives none.
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations localizations = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Text(localizations.recoverPlaylistMessage),
            ),
          ),
          const SizedBox(height: 12),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            overflowSpacing: 8,
            children: [
              PlatformTextButton(
                logName: "playlist.discardRecovery",
                onPressed: () => onAnswer(false),
                child: Text(localizations.recoverPlaylistDiscard),
              ),
              PlatformFilledButton(
                logName: "playlist.recover",
                autofocus: true,
                onPressed: () => onAnswer(true),
                child: Text(localizations.recoverPlaylistRecover),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
