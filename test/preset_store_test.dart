import "dart:io";

import "package:amped/src/vis/preset_store.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

const String _source =
    "amped-preset 1\nname: Mine\n[shape s]\npoints: 2\nx = i\n";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late PresetStore store;

  setUp(() {
    temp = Directory.systemTemp.createTempSync("amped_presets");
    store = PresetStore(folder: () async => Directory("${temp.path}/presets"));
  });
  tearDown(() => temp.deleteSync(recursive: true));

  File write(String name, String text) =>
      File("${temp.path}/$name")..writeAsStringSync(text);

  test("every bundled preset is in the app's assets and loads", () async {
    final loaded = await store.load();
    expect(loaded.map((p) => p.id), [
      for (final name in PresetStore.bundled) "preset.bundled.$name",
    ]);
    expect(loaded.any(PresetStore.isUserPreset), isFalse);
    expect(
      Directory("assets/visualizers").listSync(),
      hasLength(PresetStore.bundled.length),
    );
  });

  test("a preset saved before is loaded from the same folder", () async {
    final folder = Directory("${temp.path}/presets")..createSync();
    File("${folder.path}/old_one.ampvis").writeAsStringSync(_source);
    final loaded = await store.load();
    expect(loaded.last.id, "preset.user.old_one");
    expect(loaded, hasLength(PresetStore.bundled.length + 1));
  });

  test("MilkDrop's notice is listed with the app's licenses", () async {
    store
      ..registerLicenses()
      ..registerLicenses();
    final entries = await LicenseRegistry.licenses
        .where((entry) => entry.packages.contains("MilkDrop 2"))
        .toList();
    expect(entries, hasLength(1));
    final text = entries.single.paragraphs.map((p) => p.text).join(" ");
    expect(text, startsWith("Copyright 2005-2013 Nullsoft, Inc."));
    expect(text, contains("Redistributions in binary form"));
    expect(text, endsWith("POSSIBILITY OF SUCH DAMAGE."));
  });

  test("an added preset is kept, found again and removed", () async {
    final added = await store.add(write("My: Preset!.ampvis", _source).path);
    expect(added.id, "preset.user.my_preset_");
    expect(PresetStore.isUserPreset(added), isTrue);
    expect((await store.load()).last.id, added.id);
    await store.remove(added);
    expect(await store.load(), hasLength(PresetStore.bundled.length));
  });

  test("the same file isn't added twice, another of its name is", () async {
    final file = write("a.ampvis", _source);
    final first = await store.add(file.path);
    expect((await store.add(file.path)).id, first.id);
    file.writeAsStringSync("$_source// changed\n");
    expect((await store.add(file.path)).id, "preset.user.a-2");
  });

  test("a preset with a mistake, or too large, isn't copied", () async {
    await expectLater(
      store.add(write("bad.ampvis", "$_source y = nope\n").path),
      throwsA(isA<PresetError>()),
    );
    await expectLater(
      store.add(write("big.ampvis", "x" * 70000).path),
      throwsA(isA<PresetError>()),
    );
    expect(Directory("${temp.path}/presets").existsSync(), isFalse);
  });

  test("a bundled preset can't be removed", () async {
    final bundled = (await store.load()).first;
    await store.remove(bundled);
    expect(await store.load(), hasLength(PresetStore.bundled.length));
  });
}
