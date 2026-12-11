import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/amped_shell.dart";
import "tray_mini_player_options.dart";

/// Preferences > System Tray: whether the app keeps a tray icon, and whether
/// closing the main window then hides it there instead of quitting.
class SystemTrayPage extends StatelessWidget {
  const SystemTrayPage({required this.shell, super.key});

  final AmpedShell shell;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: shell,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            children: [
              Icon(Icons.notifications_none, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                localizations.systemTrayPreferences,
                style: theme.textTheme.titleMedium,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(localizations.systemTrayHint),
          const SizedBox(height: 12),
          if (shell.trayMissing) ...[
            _Notice(
              icon: Icons.warning_amber_outlined,
              color: theme.colorScheme.error,
              text: localizations.trayMissing,
            ),
            const SizedBox(height: 12),
          ],
          RadioGroup<TrayMode>(
            groupValue: shell.trayMode,
            onChanged: (mode) {
              if (mode != null) shell.setTrayMode(mode);
            },
            child: Column(
              children: [
                for (final mode in TrayMode.available)
                  _ModeCard(
                    mode: mode,
                    selected: shell.trayMode == mode,
                    title: _label(localizations, mode),
                    hint: _hint(localizations, mode),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.menu_open, size: 20, color: theme.hintColor),
              const SizedBox(width: 8),
              Text(
                localizations.trayMenuSection,
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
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

  static String _hint(AppLocalizations localizations, TrayMode mode) =>
      switch (mode) {
        TrayMode.keepDock =>
          Platform.isMacOS
              ? localizations.trayModeKeepDockHint
              : localizations.trayModeKeepTaskbarHint,
        TrayMode.off => localizations.trayModeOffHint,
        TrayMode.hideDock =>
          Platform.isMacOS
              ? localizations.trayModeHideDockHint
              : localizations.trayModeHideTaskbarHint,
      };
}

/// One tray mode: an icon, its name and what it does, outlined when chosen.
class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.mode,
    required this.selected,
    required this.title,
    required this.hint,
  });

  final TrayMode mode;
  final bool selected;
  final String title;
  final String hint;

  static IconData _icon(TrayMode mode) => switch (mode) {
    TrayMode.keepDock => Icons.desktop_windows_outlined,
    TrayMode.off => Icons.power_settings_new,
    TrayMode.hideDock => Icons.visibility_off_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: RadioListTile<TrayMode>(
          value: mode,
          selected: selected,
          secondary: Icon(
            _icon(mode),
            color: selected ? colors.primary : colors.onSurfaceVariant,
          ),
          title: Text(title),
          subtitle: Text(hint),
        ),
      ),
    );
  }
}

/// A short message with an icon, set apart from the options.
class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
