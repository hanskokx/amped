import "dart:convert";
import "dart:io";

import "package:amped/src/app/backup_parts.dart";
import "package:amped_backup/amped_backup.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

const String _fixtures = "test/fixtures/backup";

/// The newest format's sample. Written once, when the format is released, by
/// running this test with MAKE_BACKUP_FIXTURE set; never written again.
Future<void> _makeFixture(File fixture) async {
  final temp = Directory.systemTemp.createTempSync("fixture");
  writeLibraryRecords("${temp.path}/amped/tags.sqlite", {
    "library": [
      {"path": "/music/a.mp3", "added_at": 1},
    ],
    "playlists": [
      {"id": 1, "name": "Road"},
    ],
    "playlist_items": [
      {"playlist_id": 1, "position": 0, "location": "/music/a.mp3"},
    ],
  });
  File("${temp.path}/amped/skins/sample.wsz")
    ..createSync(recursive: true)
    ..writeAsStringSync("skin");
  File("${temp.path}/amped/Amped.m3u8").writeAsStringSync("/music/a.mp3\n");
  fixture.parent.createSync(recursive: true);
  await backupService(
    store: MemoryKeyValueStore({
      "amped.themeMode": "dark",
      "amped.settings_version.skins": 1,
    }),
    support: temp.path,
    appVersion: "0.9.0",
  ).create(fixture.path);
  temp.deleteSync(recursive: true);
}

void main() {
  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync("released"));
  tearDown(() => temp.deleteSync(recursive: true));

  test("every released format still restores", () async {
    final current = File("$_fixtures/format-$backupFormatVersion.ampcfg");
    if (!current.existsSync() &&
        Platform.environment.containsKey("MAKE_BACKUP_FIXTURE")) {
      await _makeFixture(current);
    }
    for (var version = 1; version <= backupFormatVersion; version++) {
      final support = "${temp.path}/$version";
      final store = MemoryKeyValueStore();
      final service = backupService(store: store, support: support);

      final staged = await service.stage("$_fixtures/format-$version.ampcfg");
      expect(staged.isSuccess, isTrue, reason: "format $version");
      expect(await service.applyPending(), RestoreOutcome.applied);

      expect(store.getString("amped.themeMode"), "dark");
      expect(
        readLibraryRecords("$support/amped/tags.sqlite")["playlists"],
        [
          {"id": 1, "name": "Road"},
        ],
      );
      expect(
        File("$support/amped/skins/sample.wsz").readAsStringSync(),
        "skin",
      );
    }
  });

  test("the schema names every document and column a backup holds", () {
    final schema = jsonDecode(
      File(
        "docs/schemas/ampcfg-$backupFormatVersion.json",
      ).readAsStringSync(),
    ) as Map<String, Object?>;
    final defs = schema[r"$defs"]! as Map<String, Object?>;
    final reader = BackupReader.open(
      File("$_fixtures/format-$backupFormatVersion.ampcfg").readAsBytesSync(),
    ).value;

    Map<String, Object?> properties(Object? definition) =>
        (definition! as Map)["properties"] as Map<String, Object?>;

    expect(
      properties(defs["manifest"]).keys,
      containsAll((reader.json("manifest.json")! as Map).keys),
    );
    final library = properties(defs["library"]);
    final rows = readLibraryRecords("${temp.path}/none");
    expect(library.keys.toSet(), rows.keys.toSet());
    expect(defs.keys, containsAll(["settings", "discs"]));
  });
}
