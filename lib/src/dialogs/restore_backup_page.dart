import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

/// Warns that restoring replaces the current setup; [onAnswer] gets true to
/// go ahead. Cancel has the focus.
class RestoreBackupPage extends StatelessWidget {
  const RestoreBackupPage({
    required this.details,
    required this.onAnswer,
    this.fill = false,
    super.key,
  });

  /// The backup's file, then when and where it was made.
  final String details;
  final ValueChanged<bool> onAnswer;

  /// Whether to take all the height given, with the buttons at the bottom, as
  /// in a window of a fixed size.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            fit: fill ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DialogHero(
                    icon: Icons.restore,
                    foreground: scheme.error,
                    dimension: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    localizations.restoreWarningTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    details,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    localizations.restoreWarningBody,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    localizations.restoreWarningNext,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PlatformTextButton(
                autofocus: true,
                onPressed: () => onAnswer(false),
                child: Text(localizations.cancel),
              ),
              const SizedBox(width: 8),
              PlatformFilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
                onPressed: () => onAnswer(true),
                child: Text(localizations.restoreAction),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
