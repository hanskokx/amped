import "dart:io";

import "package:amped/main.dart";
import "package:amped/src/app/backup_parts.dart";
import "package:amped/src/mobile/background_refresh.dart";
import "package:amped/src/mobile/mobile_app.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("a phone's backup carries the list phones keep", () {
    List<String> lists({required bool phone}) => [
      for (final part in backupParts(
        store: MemoryKeyValueStore(),
        support: "/s",
        phone: phone,
      ))
        ...part.files.where((path) => path.contains("/amped/Amped.")),
    ];

    expect(lists(phone: true), ["/s/amped/Amped.pls"]);
    expect(lists(phone: false), ["/s/amped/Amped.m3u8"]);
  });

  late Directory temp;

  setUp(() => temp = Directory.systemTemp.createTempSync("startup"));
  tearDown(() => temp.deleteSync(recursive: true));

  test("the known settings versions match both platforms' migrations", () {
    expect(knownSettingsVersions, {
      for (final feature in [
        ...desktopSettingsMigrations,
        ...mobileSettingsMigrations,
      ])
        feature.id: feature.migrations.length,
    });
  });

  test("a restored old setting is migrated at the same start", () async {
    final support = temp.path;
    // Saved by a release before the skins' first step.
    final old = MemoryKeyValueStore({"amped.themeMode": "old"});
    final file = "$support/old.ampcfg";
    await backupService(store: old, support: support).create(file);
    final store = MemoryKeyValueStore({
      "amped.settings_version.skins": 1,
      "amped.themeMode": "current",
    });
    await backupService(store: store, support: support).stage(file);
    var ran = false;

    await restoreAtStartup(
      store,
      [_Skins(() => ran = true)],
      support: support,
    );

    expect(store.getString("amped.themeMode"), "old");
    expect(ran, isTrue);
    expect(store.getInt("amped.settings_version.skins"), 1);
  });

  test("a whole setup round trips through the app's parts", () async {
    final from = "${temp.path}/from";
    final to = "${temp.path}/to";
    writeLibraryRecords("$from/amped/tags.sqlite", {
      "library": [
        {"path": "$from/amped/Music/a.mp3", "added_at": 1},
      ],
    });
    File("$from/studio_fonts/f.ttf")
      ..createSync(recursive: true)
      ..writeAsStringSync("font");
    final file = "${temp.path}/all.ampcfg";
    await backupService(
      store: MemoryKeyValueStore(),
      support: from,
    ).create(file);

    final store = MemoryKeyValueStore();
    await backupService(store: store, support: to).stage(file);
    await restoreAtStartup(store, const [], support: to);

    expect(
      readLibraryRecords("$to/amped/tags.sqlite")["library"],
      [
        {"path": "$to/amped/Music/a.mp3", "added_at": 1},
      ],
    );
    expect(File("$to/studio_fonts/f.ttf").readAsStringSync(), "font");
  });

  test("the background refresh waits for a pending restore", () async {
    final sources = LibrarySourceManager(
      local: MediaLibrary(),
      credentials: SecureCredentialStore(storage: MemorySecureStore()),
      store: MemoryKeyValueStore({"amped.library_sources": "not json"}),
    );

    final ran = await BackgroundRefresh.run(
      manager: sources,
      restorePending: () async => true,
    );

    expect(ran, isTrue);
    expect(sources.remotes, isEmpty);
    sources.dispose();
  });
}

class _Skins implements SettingsMigrations {
  _Skins(this.onRun);

  final void Function() onRun;

  @override
  String get id => "skins";

  @override
  List<SettingsMigration> get migrations => [
    SettingsMigration(version: 1, name: "test", run: (_) => onRun()),
  ];
}
