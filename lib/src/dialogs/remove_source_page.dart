import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

/// Asks [question] about removing a remote source; [onAnswer] gets true to
/// remove it.
class RemoveSourcePage extends StatelessWidget {
  const RemoveSourcePage({
    required this.question,
    required this.onAnswer,
    super.key,
  });

  final String question;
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
          // Removing a source cuts it off: the emblem wears the error
          // colour, like the button that does it.
          DialogHero(icon: Icons.link_off, foreground: scheme.error),
          const SizedBox(height: 16),
          Text(question, textAlign: TextAlign.center),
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
                child: Text(localizations.libraryRemoveSource),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
