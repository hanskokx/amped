/// The system tray icon and its menu.
///
/// * [TrayHost] is what the app drives: a tray icon with a menu of
///   [NativeMenuItem]s that can be rebuilt, or brought up to date in place.
/// * [MacTrayHost] is the macOS one, with its own native status item.
///   Elsewhere the app supplies a host (see [TrayHost.native]).
/// * [encodeTrayMenu] is the pure description of a menu that crosses to the
///   native side.
library;

export "src/mac_tray_host.dart";
export "src/tray_host.dart";
export "src/tray_menu_spec.dart";
