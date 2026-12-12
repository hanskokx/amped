import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/system_tray_bloc.dart";
import "../classes/tray_mini_player_prefs.dart";
import "../classes/tray_mode.dart";
import "tray_mini_player_options.dart";

/// The System Tray page of the Preferences dialog.
const PreferencesPage systemTrayPreferences = PreferencesPage("systemTray");

/// Preferences > System Tray: whether the app keeps a tray icon, and whether
/// closing the main window then hides it there instead of quitting.
class SystemTrayPage extends StatelessWidget {
  const SystemTrayPage({
    required this.tray,
    required this.onModeChanged,
    required this.onMiniPlayerChanged,
    super.key,
  });

  final SystemTrayBloc tray;

  /// Switches the tray mode: starting or stopping the icon is the app's.
  final ValueChanged<TrayMode> onModeChanged;

  /// Changes what the tray menu's mini-player shows.
  final ValueChanged<TrayMiniPlayerPrefs> onMiniPlayerChanged;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({
    required SystemTrayBloc tray,
    required ValueChanged<TrayMode> onModeChanged,
    required ValueChanged<TrayMiniPlayerPrefs> onMiniPlayerChanged,
  }) => PreferencesPageSpec(
    page: systemTrayPreferences,
    title: (localizations) => localizations.systemTrayPreferences,
    icon: Icons.web_asset_outlined,
    builder: (context, {required active}) => SystemTrayPage(
      tray: tray,
      onModeChanged: onModeChanged,
      onMiniPlayerChanged: onMiniPlayerChanged,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return BlocBuilder<SystemTrayBloc, SystemTrayState>(
      bloc: tray,
      builder: (context, state) => ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (state.missing && state.mode.usesTray) ...[
            _Notice(
              icon: Icons.warning_amber_outlined,
              color: Theme.of(context).colorScheme.error,
              text: localizations.trayMissing,
            ),
            const SizedBox(height: 12),
          ],
          PreferencesGroup(
            icon: Icons.web_asset_outlined,
            title: localizations.systemTrayPreferences,
            hint: localizations.systemTrayHint,
            child: RadioGroup<TrayMode>(
              groupValue: state.mode,
              onChanged: (mode) {
                if (mode != null) onModeChanged(mode);
              },
              child: Column(
                children: [
                  for (final mode in TrayMode.available)
                    _ModeTile(
                      mode: mode,
                      selected: state.mode == mode,
                      title: _label(localizations, mode),
                      hint: _hint(localizations, mode),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          PreferencesGroup(
            icon: Icons.menu_open,
            title: localizations.trayMenuSection,
            child: TrayMiniPlayerOptions(
              options: state.miniPlayer,
              onChanged: onMiniPlayerChanged,
            ),
          ),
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

/// One tray mode: an icon, its name and what it does.
class _ModeTile extends StatelessWidget {
  const _ModeTile({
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
    return Material(
      type: MaterialType.transparency,
      child: RadioListTile<TrayMode>(
        value: mode,
        selected: selected,
        secondary: Icon(_icon(mode)),
        title: Text(title),
        subtitle: Text(hint),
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
