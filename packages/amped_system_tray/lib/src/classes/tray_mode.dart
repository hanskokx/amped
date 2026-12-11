import "package:amped_storage/amped_storage.dart";

/// How the app uses the system tray (the menu bar on macOS, the
/// notification area on Windows and Linux).
enum TrayMode {
  /// A tray icon, and the Dock icon too. Closing the main window hides the
  /// windows instead of quitting.
  keepDock,

  /// No tray icon. Closing the main window quits.
  off,

  /// A tray icon and no Dock icon (on Windows and Linux, no taskbar entry).
  /// Closing the main window hides the windows instead of quitting.
  hideDock;

  static const String _key = "amped.tray_mode";

  /// The modes the user can pick.
  static const List<TrayMode> available = [keepDock, off, hideDock];

  /// Whether this mode shows a tray icon.
  bool get usesTray => this != off;

  /// Whether this mode takes the app out of the Dock.
  bool get hidesDock => this == hideDock;

  /// The saved mode: the tray on, with the Dock icon, until the user says
  /// otherwise.
  static TrayMode load(KeyValueStore store) {
    final name = store.getString(_key);
    for (final mode in available) {
      if (mode.name == name) return mode;
    }
    return keepDock;
  }

  Future<void> save(KeyValueStore store) => store.setString(_key, name);
}
