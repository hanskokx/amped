import "dart:io";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_backup/amped_backup.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:path_provider/path_provider.dart";

import "app_injector.dart";

/// The latest step of every feature's settings migrations, on the desktop and
/// on phones: a backup from either restores on the other, and one with a later
/// step than these is from a newer release. A test holds it to the lists.
const Map<String, int> knownSettingsVersions = {
  "eq_presets": 1,
  "mobile_menu_guide": 1,
  "skins": 1,
};

/// Everything a backup of the setup in [support] carries.
List<BackupPart> backupParts({
  required KeyValueStore store,
  required String support,
  bool? phone,
}) {
  final handheld = phone ?? (Platform.isAndroid || Platform.isIOS);
  // Phones keep the current playlist in a list of another kind.
  final list = handheld ? "Amped.pls" : "Amped.m3u8";
  final paths = PortablePaths(support);
  final library = "$support/amped/tags.sqlite";
  final discs = "$support/amped/discs.sqlite";
  return [
    // Before the settings, which it may ask to leave the chosen skin be.
    SkinsPart(
      Directory("$support/amped/skins"),
      store: store,
      classicOnly: handheld,
    ),
    SettingsPart(store, knownVersions: knownSettingsVersions, paths: paths),
    RecordsPart(
      "library.json",
      read: () => readLibraryRecords(library),
      write: (records) => writeLibraryRecords(library, {
        for (final MapEntry(:key, :value) in (records as Map).entries)
          key as String: _rows(value),
      }),
      paths: paths,
      locationColumns: const {"library": "path", "playlist_items": "location"},
      database: library,
      tables: true,
    ),
    RecordsPart(
      "discs.json",
      read: () => readDiscRecords(discs),
      write: (records) => writeDiscRecords(discs, _rows(records)),
      paths: paths,
      database: discs,
    ),
    FilesPart.folder("files/presets", Directory("$support/amped/presets")),
    FilesPart.folder("files/fonts", Directory("$support/studio_fonts")),
    FilesPart.playlist(
      "playlist.m3u8",
      File("$support/amped/$list"),
      paths,
    ),
  ];
}

List<Map<String, Object?>> _rows(Object? value) => [
  for (final row in value! as List) (row as Map).cast<String, Object?>(),
];

/// The backup service over the setup in [support].
BackupService backupService({
  required KeyValueStore store,
  required String support,
  String appVersion = "",
}) => BackupService(
  support: support,
  parts: backupParts(store: store, support: support),
  appVersion: appVersion,
);

/// Applies a restore staged before the last quit, then runs [migrations] on
/// what it brought. Called before anything reads a setting or opens a
/// database, and only by the one copy of Amped that is running.
Future<void> restoreAtStartup(
  KeyValueStore store,
  List<SettingsMigrations> migrations, {
  String? support,
}) async {
  final folder = support ?? (await getApplicationSupportDirectory()).path;
  final service = backupService(store: store, support: folder);
  if (await service.applyPending() == null) return;
  await AppInjector.migrateSettings(store, migrations);
}
