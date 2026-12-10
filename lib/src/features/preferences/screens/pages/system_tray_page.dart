import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/amped_shell.dart";
import "../../../../platform/tray_mode.dart";
import "tray_mini_player_options.dart";

/// Preferences > System Tray: whether the app keeps a tray icon, and whether
/// closing the main window then hides it there instead of quitting.
class SystemTrayPage extends StatelessWidget {
  const SystemTrayPage({required this.shell, super.key});

  final AmpedShell shell;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: shell,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            localizations.systemTrayPreferences,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(localizations.systemTrayHint),
          if (shell.trayMissing) ...[
            const SizedBox(height: 8),
            Text(
              localizations.trayMissing,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 8),
          RadioGroup<TrayMode>(
            groupValue: shell.trayMode,
            onChanged: (mode) {
              if (mode != null) shell.setTrayMode(mode);
            },
            child: Column(
              children: [
                for (final mode in TrayMode.available)
                  RadioListTile<TrayMode>(
                    dense: true,
                    value: mode,
                    title: Text(_label(localizations, mode)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TrayMiniPlayerOptions(shell: shell),
        ],
      ),
    );
  }

  static String _label(AppLocalizations localizations, TrayMode mode) =>
      switch (mode) {
        TrayMode.keepDock =>
          Platform.isMacOS
              ? localizations.trayModeKeepDock
              : localizations.trayModeKeepTaskbar,
        TrayMode.off => localizations.trayModeOff,
        TrayMode.hideDock =>
          Platform.isMacOS
              ? localizations.trayModeHideDock
              : localizations.trayModeHideTaskbar,
      };
}
