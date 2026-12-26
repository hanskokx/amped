import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/system_tray_bloc.dart";
import "../classes/tray_mini_player_prefs.dart";
import "../classes/tray_mode.dart";
import "../generated/system_tray_localizations.dart";

/// The system tray's groups on the General page: what closing the main window
/// does, and what the tray menu shows. The modes are radios with their own
/// pictures and explanations, the mini-player options checkbox rows, the two
/// it holds set in beneath it.
List<PreferenceGroup> trayPreferences({
  required SystemTrayState state,
  required ValueChanged<TrayMode> onModeChanged,
  required ValueChanged<TrayMiniPlayerPrefs> onMiniPlayerChanged,
  required AppLocalizations localizations,
}) {
  final l10n = lookupSystemTrayLocalizations(
    Locale(localizations.localeName.split("_").first),
  );
  final options = state.miniPlayer;
  String label(TrayMode mode) => switch (mode) {
    TrayMode.keepDock =>
      Platform.isMacOS ? l10n.trayModeKeepDock : l10n.trayModeKeepTaskbar,
    TrayMode.off => l10n.trayModeOff,
    TrayMode.hideDock =>
      Platform.isMacOS ? l10n.trayModeHideDock : l10n.trayModeHideTaskbar,
  };
  String hint(TrayMode mode) => switch (mode) {
    TrayMode.keepDock =>
      Platform.isMacOS
          ? l10n.trayModeKeepDockHint
          : l10n.trayModeKeepTaskbarHint,
    TrayMode.off => l10n.trayModeOffHint,
    TrayMode.hideDock =>
      Platform.isMacOS
          ? l10n.trayModeHideDockHint
          : l10n.trayModeHideTaskbarHint,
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
      title: l10n.systemTray,
      icon: Icons.web_asset_outlined,
      hint: l10n.systemTrayHint,
      items: [
        if (state.missing && state.mode.usesTray)
          PreferenceCustom(
            id: "trayMissing",
            label: l10n.trayMissing,
            builder: (context) => Padding(
              padding: const EdgeInsets.all(8),
              child: _Notice(
                icon: Icons.warning_amber_outlined,
                color: Theme.of(context).colorScheme.error,
                text: l10n.trayMissing,
              ),
            ),
          ),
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
      title: l10n.trayMenuSection,
      icon: Icons.menu_open,
      items: [
        PreferenceToggle(
          id: "miniPlayer",
          label: l10n.trayMiniPlayerShow,
          value: options.enabled,
          onChanged: (value) =>
              onMiniPlayerChanged(options.copyWith(enabled: value)),
        ),
        PreferenceToggle(
          id: "miniPlayerArtwork",
          label: l10n.trayMiniPlayerArtwork,
          value: options.artwork,
          indented: true,
          onChanged: options.enabled
              ? (value) => onMiniPlayerChanged(options.copyWith(artwork: value))
              : null,
        ),
        PreferenceToggle(
          id: "miniPlayerProgress",
          label: l10n.trayMiniPlayerProgress,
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
