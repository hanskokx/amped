import "dart:io";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/system_tray_bloc.dart";
import "../classes/tray_mini_player_prefs.dart";
import "../classes/tray_mode.dart";
import "../generated/system_tray_localizations.dart";

/// The System Tray page of the Preferences dialog.
const PreferencesPage systemTrayPreferences = PreferencesPage("systemTray");

/// The System Tray page as the Preferences dialog lists it.
PreferencesPageSpec systemTrayPageSpec({
  required SystemTrayBloc tray,
  required ValueChanged<TrayMode> onModeChanged,
  required ValueChanged<TrayMiniPlayerPrefs> onMiniPlayerChanged,
}) => PreferencesPageSpec(
  page: systemTrayPreferences,
  title: (localizations) => lookupSystemTrayLocalizations(
    Locale(localizations.localeName.split("_").first),
  ).systemTrayPreferences,
  icon: Icons.web_asset_outlined,
  builder: (context, {required active}) => SystemTrayPage(
    tray: tray,
    onModeChanged: onModeChanged,
    onMiniPlayerChanged: onMiniPlayerChanged,
  ),
);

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

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [SystemTrayLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final localizations = SystemTrayLocalizations.of(context);
          return BlocBuilder<SystemTrayBloc, SystemTrayState>(
            bloc: tray,
            builder: (context, state) => PreferencesList(
              children: [
                PreferencesPageHeader(
                  icon: Icons.web_asset_outlined,
                  text: localizations.systemTrayPreferences,
                  hint: localizations.systemTrayPreferencesHint,
                ),
                const SizedBox(height: 12),
                if (state.missing && state.mode.usesTray) ...[
                  _Notice(
                    icon: Icons.warning_amber_outlined,
                    color: Theme.of(context).colorScheme.error,
                    text: localizations.trayMissing,
                  ),
                  const SizedBox(height: 12),
                ],
                for (final group in trayPreferences(
                  state: state,
                  onModeChanged: onModeChanged,
                  onMiniPlayerChanged: onMiniPlayerChanged,
                  localizations: localizations,
                )) ...[
                  PreferencesGroupView(group: group),
                  const SizedBox(height: 16),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The System Tray page's groups: what closing the main window does, and what
/// the tray menu shows. The page this style is taken from: the modes are
/// radios with their own pictures and explanations, the mini-player options
/// checkbox rows, the two it holds set in beneath it.
List<PreferenceGroup> trayPreferences({
  required SystemTrayState state,
  required ValueChanged<TrayMode> onModeChanged,
  required ValueChanged<TrayMiniPlayerPrefs> onMiniPlayerChanged,
  required SystemTrayLocalizations localizations,
}) {
  final options = state.miniPlayer;
  String label(TrayMode mode) => switch (mode) {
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
  String hint(TrayMode mode) => switch (mode) {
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
  IconData icon(TrayMode mode) => switch (mode) {
    // A window with a bar along the bottom: the Dock, or the taskbar.
    TrayMode.keepDock => Icons.call_to_action_outlined,
    TrayMode.off => Icons.power_settings_new,
    TrayMode.hideDock => Icons.visibility_off_outlined,
  };
  return [
    PreferenceGroup(
      id: "behavior",
      title: localizations.trayBehaviorSection,
      icon: Icons.web_asset_outlined,
      hint: localizations.systemTrayHint,
      items: [
        PreferenceChoice<TrayMode>(
          id: "mode",
          label: "",
          value: state.mode,
          values: TrayMode.available,
          labelOf: label,
          subtitleOf: hint,
          iconOf: icon,
          onChanged: onModeChanged,
        ),
      ],
    ),
    PreferenceGroup(
      id: "menu",
      title: localizations.trayMenuSection,
      icon: Icons.menu_open,
      items: [
        PreferenceToggle(
          id: "miniPlayer",
          label: localizations.trayMiniPlayerShow,
          value: options.enabled,
          onChanged: (value) =>
              onMiniPlayerChanged(options.copyWith(enabled: value)),
        ),
        PreferenceToggle(
          id: "miniPlayerArtwork",
          label: localizations.trayMiniPlayerArtwork,
          value: options.artwork,
          indented: true,
          onChanged: options.enabled
              ? (value) => onMiniPlayerChanged(options.copyWith(artwork: value))
              : null,
        ),
        PreferenceToggle(
          id: "miniPlayerProgress",
          label: localizations.trayMiniPlayerProgress,
          value: options.progress,
          indented: true,
          onChanged: options.enabled
              ? (value) =>
                    onMiniPlayerChanged(options.copyWith(progress: value))
              : null,
        ),
      ],
    ),
  ];
}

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
            PlatformGlyph(icon, color: color),
            const SizedBox(width: 10),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
