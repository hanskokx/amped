import "dart:io";
import "dart:ui" show VoidCallback;

import "package:window_dock/window_dock.dart";

import "mac_tray_host.dart";

/// A tray icon with a menu, on one platform.
abstract interface class TrayHost {
  /// The host this package has for the platform, or null where it has none
  /// (the app then supplies its own).
  static TrayHost? native() => Platform.isMacOS ? MacTrayHost() : null;

  /// Whether the system accepted the tray icon. On macOS and Windows that is
  /// known at once; Linux registers with the panel later.
  bool get available;

  /// Puts the tray icon in place: the picture from the Flutter asset
  /// [iconAsset], the [tooltip], and the menu [items]. Returns whether it
  /// could. [onActivate] is called when the icon is clicked on a platform
  /// where that does not open the menu (the app then shows its own popup);
  /// the menu is for a right click there.
  Future<bool> start({
    required String iconAsset,
    required String tooltip,
    required List<NativeMenuItem> items,
    VoidCallback? onActivate,
  });

  /// Replaces the menu with [items]. Use it when what the menu lists changed.
  void setMenu(List<NativeMenuItem> items);

  /// Brings the menu up to date with [items], which list the same entries as
  /// the current menu: labels, enabled and check states change in place and
  /// an open menu is not closed. With [partial], [items] are only the first
  /// entries of the menu and the rest is left alone.
  void update(List<NativeMenuItem> items, {bool partial = false});

  /// Removes the tray icon.
  void dispose();
}
