part of "system_tray_bloc.dart";

/// How the app uses the system tray.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class SystemTrayState with SystemTrayStateMappable {
  const SystemTrayState({
    this.mode = TrayMode.keepDock,
    this.miniPlayer = const TrayMiniPlayerPrefs(),
    this.missing = false,
  });

  final TrayMode mode;

  /// What the tray menu's mini-player shows.
  final TrayMiniPlayerPrefs miniPlayer;

  /// Whether the desktop has no tray for the icon, though the user wants
  /// one.
  final bool missing;
}
