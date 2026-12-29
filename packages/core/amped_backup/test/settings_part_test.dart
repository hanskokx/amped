import "dart:convert";
import "dart:io";

import "package:amped_backup/amped_backup.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path/path.dart" as p;

final paths = PortablePaths("/old", context: p.posix);
final newPaths = PortablePaths("/new", context: p.posix);

SettingsPart partFor(
  KeyValueStore store, {
  Map<String, int> versions = const {"skins": 1},
  PortablePaths? at,
}) => SettingsPart(store, knownVersions: versions, paths: at ?? paths);

Future<BackupReader> backupOf(SettingsPart part) async {
  final writer = BackupWriter();
  await part.export(writer);
  return BackupReader.open(
    writer.encode(
      BackupManifest(
        appVersion: "1",
        platform: "macos",
        createdAt: DateTime.utc(2026),
      ),
    ),
  ).value;
}

Future<void> restore(
  KeyValueStore into,
  BackupReader input, {
  bool samePlatform = true,
}) => partFor(into, at: newPaths).restore(
  input,
  RestoreContext(samePlatform: samePlatform, paths: newPaths),
);

void main() {
  test("reverting gives back every setting as it was, logins too", () async {
    final temp = Directory.systemTemp.createTempSync("settings");
    addTearDown(() => temp.deleteSync(recursive: true));
    final store = MemoryKeyValueStore({
      "amped.radio_favorites": ["http://me:pw@host/stream"],
      "amped.eq_preamp": 2.0,
      "amped.remote.one": "kept",
    });
    final part = partFor(store);

    await part.snapshot(temp);
    await store.setStringList("amped.radio_favorites", []);
    await store.remove("amped.eq_preamp");
    await store.setString("amped.themeMode", "light");
    await part.revert(temp);

    expect(
      store.getValue("amped.radio_favorites"),
      ["http://me:pw@host/stream"],
    );
    expect(store.getDouble("amped.eq_preamp"), 2.0);
    expect(store.getValue("amped.themeMode"), isNull);
    expect(store.getValue("amped.remote.one"), "kept");
  });

  test("each kind of value round trips", () async {
    final from = MemoryKeyValueStore({
      "amped.auto_resume": true,
      "amped.pl_position": 3,
      "amped.eq_preamp": 2.0,
      "amped.themeMode": "dark",
      "amped.radio_favorites": ["a", "b"],
    });
    final into = MemoryKeyValueStore();

    await restore(into, await backupOf(partFor(from)));

    expect(into.getValue("amped.auto_resume"), isTrue);
    expect(into.getValue("amped.pl_position"), 3);
    expect(into.getDouble("amped.eq_preamp"), 2.0);
    expect(into.getValue("amped.themeMode"), "dark");
    expect(into.getValue("amped.radio_favorites"), ["a", "b"]);
  });

  test("never and unlisted keys are not exported", () async {
    final from = MemoryKeyValueStore({
      "amped.file_types": "x",
      "amped.starting": true,
      "other.key": 1,
      "amped.themeMode": "dark",
    });

    final backup = await backupOf(partFor(from));

    expect((backup.json("settings.json")! as Map).keys, ["amped.themeMode"]);
  });

  test("a restore replaces listed settings and leaves the others", () async {
    final into = MemoryKeyValueStore({
      "amped.auto_resume": true,
      "amped.file_types": "mine",
    });

    await restore(into, await backupOf(partFor(MemoryKeyValueStore())));

    expect(into.containsKey("amped.auto_resume"), isFalse);
    expect(into.getString("amped.file_types"), "mine");
  });

  test("same-platform keys are skipped from another platform", () async {
    final from = MemoryKeyValueStore({"amped.ui_scale": 2.0});
    final into = MemoryKeyValueStore({"amped.ui_scale": 1.0});

    await restore(into, await backupOf(partFor(from)), samePlatform: false);

    expect(into.getDouble("amped.ui_scale"), 1.0);
  });

  test("unlisted keys in a backup are ignored", () async {
    final writer = BackupWriter()
      ..json("settings.json", {
        "evil.key": {"type": "string", "value": "x"},
        "amped.file_types": {"type": "string", "value": "x"},
      });
    final into = MemoryKeyValueStore();

    await restore(
      into,
      BackupReader.open(
        writer.encode(
          BackupManifest(
            appVersion: "1",
            platform: "macos",
            createdAt: DateTime.utc(2026),
          ),
        ),
      ).value,
    );

    expect(into.keys, isEmpty);
  });

  test("credentials are stripped from addresses, also in JSON text", () async {
    final from = MemoryKeyValueStore({
      "amped.library_sources": jsonEncode([
        {"server": "https://u:secret@host/x"},
      ]),
      "amped.radio_favorites": ["https://u:secret@radio/live"],
    });

    final backup = await backupOf(partFor(from));

    expect(jsonEncode(backup.json("settings.json")), isNot(contains("secret")));
  });

  test("an address in the middle of a text loses its login too", () async {
    final from = MemoryKeyValueStore({
      "amped.radio_favorites": [
        jsonEncode({"name": "Mine (http://u:secret@radio/live?token=secret)"}),
      ],
      "amped.rip_template": "What? {artist} & {title}",
    });
    final into = MemoryKeyValueStore();

    final backup = await backupOf(partFor(from));
    await restore(into, backup);

    expect(jsonEncode(backup.json("settings.json")), isNot(contains("secret")));
    expect(
      into.getString("amped.rip_template"),
      "What? {artist} & {title}",
    );
  });

  test("modern skins' options and download settings come along", () async {
    final from = MemoryKeyValueStore({
      "wasabi.private.Color Themes.Mine": "Blue",
      "downloads.settings": '{"wifiOnly":true}',
      "downloads.queue": "[]",
      "downloads.pending": "[]",
    });
    final into = MemoryKeyValueStore();

    await restore(into, await backupOf(partFor(from)));

    expect(
      into.keys,
      unorderedEquals([
        "wasabi.private.Color Themes.Mine",
        "downloads.settings",
      ]),
    );
  });

  test("paths in Amped's folder move with it", () async {
    final from = MemoryKeyValueStore({"amped.rip_folder": "/old/rips"});
    final into = MemoryKeyValueStore();

    await restore(into, await backupOf(partFor(from)));

    expect(into.getString("amped.rip_folder"), "/new/rips");
  });

  test("a settings version the backup lacks is removed", () async {
    final into = MemoryKeyValueStore({"amped.settings_version.skins": 1});

    await restore(into, await backupOf(partFor(MemoryKeyValueStore())));

    expect(into.containsKey("amped.settings_version.skins"), isFalse);
  });

  test("newer settings are refused", () async {
    for (final from in [
      MemoryKeyValueStore({"amped.settings_version.skins": 9}),
      MemoryKeyValueStore({"amped.settings_version.unheard_of": 1}),
    ]) {
      final backup = await backupOf(partFor(from));

      expect(
        partFor(MemoryKeyValueStore()).check(backup),
        BackupFailure.newerRelease,
      );
    }
    final current = MemoryKeyValueStore({"amped.settings_version.skins": 1});
    expect(partFor(current).check(await backupOf(partFor(current))), isNull);
  });

  test("a malformed settings document is damaged", () {
    final writer = BackupWriter()..json("settings.json", {"amped.x": 3});
    final backup = BackupReader.open(
      writer.encode(
        BackupManifest(
          appVersion: "1",
          platform: "macos",
          createdAt: DateTime.utc(2026),
        ),
      ),
    ).value;

    expect(partFor(MemoryKeyValueStore()).check(backup), BackupFailure.damaged);
  });

  test("watched and rip folders are places to check", () async {
    final backup = await backupOf(
      partFor(
        MemoryKeyValueStore({
          "amped.watch_folders": ["/old/w", "/music"],
          "amped.rip_folder": "/rips",
          "amped.video_folders": ["content://tree/1\nMovies"],
        }),
      ),
    );
    final part = partFor(MemoryKeyValueStore());

    expect(
      part.locations(
        backup,
        RestoreContext(samePlatform: true, paths: newPaths),
      ),
      ["/new/w", "/music", "/rips"],
    );
    expect(
      part.locations(
        backup,
        RestoreContext(samePlatform: false, paths: newPaths),
      ),
      isEmpty,
    );
    expect(part.videoFolders(backup), ["Movies"]);
  });
}
