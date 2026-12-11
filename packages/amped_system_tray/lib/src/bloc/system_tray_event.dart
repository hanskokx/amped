part of "system_tray_bloc.dart";

/// What changes how the system tray is used.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class SystemTrayEvent with SystemTrayEventMappable {
  const SystemTrayEvent();
}

/// The user picked how the app uses the tray.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class SystemTrayModeChanged extends SystemTrayEvent
    with SystemTrayModeChangedMappable {
  const SystemTrayModeChanged(this.mode);

  final TrayMode mode;
}

/// The user changed what the tray menu's mini-player shows.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class SystemTrayMiniPlayerChanged extends SystemTrayEvent
    with SystemTrayMiniPlayerChangedMappable {
  const SystemTrayMiniPlayerChanged(this.miniPlayer);

  final TrayMiniPlayerPrefs miniPlayer;
}

/// The desktop turned out to have a tray for the icon, or not.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class SystemTrayMissingChanged extends SystemTrayEvent
    with SystemTrayMissingChangedMappable {
  const SystemTrayMissingChanged({required this.missing});

  final bool missing;
}
