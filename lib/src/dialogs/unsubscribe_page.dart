import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

/// Asks [question] about unsubscribing from a podcast; [onAnswer] gets true
/// to unsubscribe.
class UnsubscribePage extends StatelessWidget {
  const UnsubscribePage({
    required this.question,
    required this.onAnswer,
    super.key,
  });

  final String question;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(question),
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
                child: Text(localizations.mlMenuUnsubscribe),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
