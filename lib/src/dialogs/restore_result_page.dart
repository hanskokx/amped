import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// What a backup or a restore has to say, a line each.
class RestoreResultPage extends StatelessWidget {
  const RestoreResultPage({
    required this.lines,
    required this.onClose,
    this.onQuit,
    super.key,
  });

  final List<String> lines;
  final VoidCallback onClose;

  /// Quits Amped, to finish a restore; null when there is nothing to quit for.
  final VoidCallback? onQuit;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final line in lines) Text(line)],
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
                child: Text(localizations.close),
              ),
              if (onQuit case final quit?) ...[
                const SizedBox(width: 8),
                PlatformFilledButton(
                  onPressed: quit,
                  child: Text(localizations.quit),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
