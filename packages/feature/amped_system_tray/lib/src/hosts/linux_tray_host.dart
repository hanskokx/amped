import "package:dbus/dbus.dart";

const List<String> _watchers = [
  "org.kde.StatusNotifierWatcher",
  "org.freedesktop.StatusNotifierWatcher",
  "com.canonical.StatusNotifierWatcher",
];

/// Whether this Linux desktop has anything to show a tray icon: a
/// StatusNotifier watcher on the session bus (the tray icon is one) that
/// has a host registered. GNOME has none unless the AppIndicator extension is
/// on; a tray icon made there is never seen.
///
/// Answers true when the bus cannot be asked, since a missing answer is not
/// the same as a missing tray.
Future<bool> linuxTrayHostAvailable() async {
  final client = DBusClient.session();
  try {
    final names = await client.listNames();
    final watcher = [
      for (final name in _watchers)
        if (names.contains(name)) name,
    ].firstOrNull;
    if (watcher == null) return false;
    try {
      final hosted = await DBusRemoteObject(
        client,
        name: watcher,
        path: DBusObjectPath("/StatusNotifierWatcher"),
      ).getProperty(watcher, "IsStatusNotifierHostRegistered");
      return hosted is! DBusBoolean || hosted.value;
    } on Object {
      return true;
    }
  } on Object {
    return true;
  } finally {
    await client.close();
  }
}
