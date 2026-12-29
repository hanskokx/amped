import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

import "../app/backup_actions.dart";

/// What a backup or a restore has to say: a heading under an emblem, then a
/// line each.
class RestoreResultPage extends StatelessWidget {
  const RestoreResultPage({
    required this.title,
    required this.kind,
    required this.lines,
    required this.onClose,
    this.onQuit,
    this.fill = false,
    super.key,
  });

  final String title;
  final NoticeKind kind;
  final List<String> lines;
  final VoidCallback onClose;

  /// Quits Amped, to finish a restore; null when there is nothing to quit for.
  final VoidCallback? onQuit;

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
                    icon: switch (kind) {
                      NoticeKind.restart => Icons.restart_alt,
                      NoticeKind.done => Icons.check_circle_outline,
                      NoticeKind.failed => Icons.error_outline,
                    },
                    foreground: kind == NoticeKind.failed
                        ? scheme.error
                        : scheme.primary,
                    dimension: 48,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  // A single sentence is centered; a list reads from the left.
                  for (final line in lines)
                    Text(
                      line,
                      textAlign: lines.length == 1
                          ? TextAlign.center
                          : TextAlign.start,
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
                onPressed: onClose,
                child: Text(
                  onQuit == null
                      ? localizations.close
                      : localizations.restoreLater,
                ),
              ),
              if (onQuit case final quit?) ...[
                const SizedBox(width: 8),
                PlatformFilledButton(
                  onPressed: quit,
                  child: Text(localizations.restoreQuit),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
