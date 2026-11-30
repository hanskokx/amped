import "dart:io";

/// The app's ID up to 0.1.4.
const String legacyAppId = "org.hadak.amped";

const String _appId = "com.ampedplayer.amped";

/// On Linux the settings, skins and presets live in a folder named after the
/// app's ID. Copies the one of [legacyAppId] to the current name, unless that
/// exists already. The old one is left alone, for anyone who goes back.
///
/// Saved logins are not carried over: the keyring files them under the ID too.
/// (macOS does its own migration, in `AppDelegate.swift`.)
Future<void> migrateLinuxData(Map<String, String> environment) async {
  final home = environment["HOME"] ?? "";
  final xdg = environment["XDG_DATA_HOME"] ?? "";
  final data = xdg.isNotEmpty ? xdg : "$home/.local/share";
  final target = Directory("$data/$_appId");
  if (await target.exists()) return;

  // A Flatpak under a new ID has a data folder of its own, apart from the old
  // one's. Its manifest lets it read that one.
  final sources = [
    Directory("$data/$legacyAppId"),
    if (environment["FLATPAK_ID"] == _appId)
      Directory("$home/.var/app/$legacyAppId/data/$legacyAppId"),
  ];
  for (final source in sources) {
    if (!await source.exists()) continue;
    // Copied aside and then renamed, so that a copy cut short is made again.
    final partial = Directory("${target.path}.migrating");
    try {
      if (await partial.exists()) await partial.delete(recursive: true);
      await _copy(source, partial);
      await partial.rename(target.path);
    } on FileSystemException catch (error) {
      // Logging is not up yet.
      stderr.writeln("Amped could not bring over its old settings: $error");
    }
    return;
  }
}

Future<void> _copy(Directory source, Directory target) async {
  await target.create(recursive: true);
  await for (final entry in source.list(followLinks: false)) {
    final path =
        "${target.path}/${entry.uri.pathSegments.lastWhere(
          (segment) => segment.isNotEmpty,
        )}";
    if (entry is Directory) {
      await _copy(entry, Directory(path));
    } else if (entry is File) {
      await entry.copy(path);
    }
  }
}
