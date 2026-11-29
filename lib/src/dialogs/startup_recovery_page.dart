import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

/// Shown after a start that didn't finish: the app came up with its built-in
/// skin in place of [skin], and asks which to go on with.
class StartupRecoveryPage extends StatelessWidget {
  const StartupRecoveryPage({
    required this.skin,
    required this.onAnswer,
    super.key,
  });

  /// The skin that was left off.
  final String skin;

  /// Gets true to put [skin] on again.
  final ValueChanged<bool> onAnswer;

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
              child: Text(localizations.startupRecoveryMessage(skin)),
            ),
          ),
          const SizedBox(height: 12),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            overflowSpacing: 8,
            children: [
              TextButton(
                onPressed: () => onAnswer(true),
                child: Text(localizations.startupRecoveryRetry),
              ),
              FilledButton(
                autofocus: true,
                onPressed: () => onAnswer(false),
                child: Text(localizations.startupRecoveryKeep),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
