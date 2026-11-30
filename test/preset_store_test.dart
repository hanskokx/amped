import "dart:io";
import "dart:math";
import "dart:typed_data";

import "package:amped/src/vis/preset_store.dart";
import "package:amped/src/vis/vis_plugins.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter_test/flutter_test.dart";

class _Context implements VisContext {
  @override
  String get title => "Song";
  @override
  int get positionSeconds => 5;
  @override
  int get lengthSeconds => 100;
}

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
      Directory("assets/presets").listSync(),
      hasLength(PresetStore.bundled.length),
    );
  });

  test("the plug-in packages' presets load and draw", () async {
    final all = await PresetStore(
      folder: () async => Directory("${temp.path}/presets"),
      builtIn: builtInVisPresets,
    ).load();
    final samples = Float32List(1024);
    for (var i = 0; i < samples.length; i++) {
      samples[i] = 0.8 * sin(i * 2 * pi * 3 / 512);
    }
    final frame = VisFrame.compute(samples, samples);
    expect(builtInVisPresets, isNotEmpty);
    for (final name in builtInVisPresets.keys) {
      final plugin = all.singleWhere((p) => p.id == "preset.bundled.$name");
      // Wide and tall, over enough frames to change effects and palettes.
      for (final (width, height) in [(320, 180), (180, 320)]) {
        final module = plugin.modules.single..init(_Context());
        final surface = VisSurface(width, height);
        for (var i = 0; i < 30; i++) {
          module.render(frame, surface);
        }
        expect(
          surface.pixels.toSet().length,
          greaterThan(1),
          reason: "$name at ${width}x$height",
        );
        module.quit();
      }
    }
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
