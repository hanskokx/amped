import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/amped_shell.dart";

/// The tray mini-player checkboxes for the System Tray preferences page: the
/// mini-player itself, and under it whether it shows the cover and the
/// progress.
class TrayMiniPlayerOptions extends StatelessWidget {
  const TrayMiniPlayerOptions({required this.shell, super.key});

  final AmpedShell shell;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: shell,
      builder: (context, _) {
        final options = shell.trayMiniPlayer;
        return Column(
          children: [
            CheckboxListTile(
              dense: true,
              value: options.enabled,
              title: Text(localizations.trayMiniPlayerShow),
              onChanged: (value) => shell.setTrayMiniPlayer(
                options.copyWith(enabled: value ?? true),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 24),
              child: Column(
                children: [
                  CheckboxListTile(
                    dense: true,
                    value: options.artwork,
                    title: Text(localizations.trayMiniPlayerArtwork),
                    onChanged: options.enabled
                        ? (value) => shell.setTrayMiniPlayer(
                            options.copyWith(artwork: value ?? true),
                          )
                        : null,
                  ),
                  CheckboxListTile(
                    dense: true,
                    value: options.progress,
                    title: Text(localizations.trayMiniPlayerProgress),
                    onChanged: options.enabled
                        ? (value) => shell.setTrayMiniPlayer(
                            options.copyWith(progress: value ?? true),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
