import "dart:convert";
import "dart:io";

import "package:amped_backup/amped_backup.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory temp;
  setUp(() => temp = Directory.systemTemp.createTempSync("skins"));
  tearDown(() => temp.deleteSync(recursive: true));

  Directory folder(String device) => Directory("${temp.path}/$device");

  void install(String device, String name, {bool modern = false}) {
    final skin = Directory("${folder(device).path}/$name")
      ..createSync(recursive: true);
    File("${skin.path}/manifest.json").writeAsStringSync(
      jsonEncode({"name": name, "format": modern ? "wasabi" : "classic"}),
    );
  }

  List<String> installed(String device) => [
    if (folder(device).existsSync())
      for (final skin in folder(device).listSync()) skin.path.split("/").last,
  ]..sort();

  SkinsPart part(
    String device,
    KeyValueStore store, {
    bool classicOnly = false,
  }) => SkinsPart(folder(device), store: store, classicOnly: classicOnly);

  Future<BackupReader> backUp(
    KeyValueStore store, {
    bool? all,
    bool? current,
  }) async {
    final settings = BackupSettings(store);
    if (all != null) await settings.setAllSkins(value: all);
    if (current != null) await settings.setCurrentSkin(value: current);
    final writer = BackupWriter();
    await part("from", store).export(writer);
    await SettingsPart(
      store,
      knownVersions: const {},
      paths: PortablePaths(temp.path),
    ).export(writer);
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

  /// Restores as the service does, the skins before the settings.
  Future<void> restore(
    KeyValueStore into,
    BackupReader input, {
    bool classicOnly = false,
  }) async {
    final context = RestoreContext(
      samePlatform: !classicOnly,
      paths: PortablePaths(temp.path),
    );
    await part("to", into, classicOnly: classicOnly).restore(input, context);
    await SettingsPart(
      into,
      knownVersions: const {},
      paths: PortablePaths(temp.path),
    ).restore(input, context);
  }

  MemoryKeyValueStore using(String skin) =>
      MemoryKeyValueStore({"amped.active_skin": skin});

  setUp(() {
    install("from", "Mine");
    install("from", "Other");
    install("to", "Theirs");
  });

  test("both choices start on", () {
    final settings = BackupSettings(MemoryKeyValueStore());

    expect([settings.allSkins, settings.currentSkin], [true, true]);
  });

  test("all skins replace the ones there", () async {
    final into = using("Theirs");

    await restore(into, await backUp(using("Mine")));

    expect(installed("to"), ["Mine", "Other"]);
    expect(into.getString("amped.active_skin"), "Mine");
  });

  test("only the current skin is added to the ones there", () async {
    final into = using("Theirs");

    await restore(into, await backUp(using("Mine"), all: false));

    expect(installed("to"), ["Mine", "Theirs"]);
    expect(into.getString("amped.active_skin"), "Mine");
  });

  test("no skins leaves them, and the chosen one, alone", () async {
    final into = using("Theirs");

    await restore(
      into,
      await backUp(using("Mine"), all: false, current: false),
    );

    expect(installed("to"), ["Theirs"]);
    expect(into.getString("amped.active_skin"), "Theirs");
  });

  test("a skin left out but already there is chosen", () async {
    install("to", "Mine");
    final into = using("Theirs");

    await restore(
      into,
      await backUp(using("Mine"), all: false, current: false),
    );

    expect(into.getString("amped.active_skin"), "Mine");
  });

  test("a phone keeps its skin over a modern one, which it skips", () async {
    install("from", "Modern", modern: true);
    final into = using("Theirs");

    await restore(
      into,
      await backUp(using("Modern"), all: false),
      classicOnly: true,
    );

    expect(installed("to"), ["Theirs"]);
    expect(into.getString("amped.active_skin"), "Theirs");
  });

  test("replacing all skins spares the one that stays chosen", () async {
    install("from", "Modern", modern: true);
    final into = using("Theirs");

    await restore(into, await backUp(using("Modern")), classicOnly: true);

    expect(installed("to"), ["Mine", "Other", "Theirs"]);
    expect(into.getString("amped.active_skin"), "Theirs");
  });

  test("the built-in base skin is always there to choose", () async {
    final into = using("Theirs");

    await restore(
      into,
      await backUp(using("Amped Classic"), all: false),
    );

    expect(into.getString("amped.active_skin"), "Amped Classic");
  });
}
