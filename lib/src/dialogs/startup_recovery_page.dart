import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

/// What to go on with after a start that didn't finish: the built-in skin
/// that is on, the skin that was left off, or that skin with what was saved
/// for it forgotten.
enum StartupRecoveryChoice { keep, retry, resetAndRetry }

/// Shown after a start that didn't finish: the app came up with its built-in
/// skin in place of [skin], and asks which to go on with.
class StartupRecoveryPage extends StatelessWidget {
  const StartupRecoveryPage({
    required this.skin,
    required this.onAnswer,
    this.canReset = false,
    super.key,
  });

  /// The skin that was left off.
  final String skin;

  /// Whether anything is saved for [skin] that could be reset.
  final bool canReset;

  final ValueChanged<StartupRecoveryChoice> onAnswer;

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
                [
                  localizations.startupRecoveryMessage(skin),
                  if (canReset) localizations.startupRecoveryResetHint,
                ].join("\n\n"),
              ),
            ),
          ),
          const SizedBox(height: 12),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            overflowSpacing: 8,
            children: [
              if (canReset)
                TextButton(
                  onPressed: () =>
                      onAnswer(StartupRecoveryChoice.resetAndRetry),
                  child: Text(localizations.startupRecoveryReset),
                ),
              TextButton(
                onPressed: () => onAnswer(StartupRecoveryChoice.retry),
                child: Text(localizations.startupRecoveryRetry),
              ),
              FilledButton(
                autofocus: true,
                onPressed: () => onAnswer(StartupRecoveryChoice.keep),
                child: Text(localizations.startupRecoveryKeep),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
