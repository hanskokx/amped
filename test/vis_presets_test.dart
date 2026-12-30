import "dart:convert";
import "dart:io";

import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/vis/studio/app_studio.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "vis_test_host.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late TestVisHost host;

  PresetStore store() => PresetStore(
    folder: () async => Directory("${temp.path}/presets"),
  );

  late MemoryKeyValueStore settings;

  TestVisHost newHost() {
    final host = TestVisHost(
      PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: AudioEngine(),
      ),
      store: settings,
      presets: store(),
    );
    addTearDown(host.dispose);
    return host;
  }

  setUp(() async {
    settings = MemoryKeyValueStore();
    temp = Directory.systemTemp.createTempSync("amped_vis_studio");
    host = newHost();
    await host.load();
  });
  tearDown(() => temp.deleteSync(recursive: true));

  /// A copy of the first preset, selected.
  Future<PresetVisPlugin> copyOfFirst() async {
    final copy = (await host.copyPreset(host.plugins.first, "Mine"))!;
    host.select(copy, 0);
    return copy;
  }

  group("A copy of a built-in preset", () {
    test("is the user's, keeps the settings and waits to be used", () async {
      final original = host.plugins.first;
      original.loadConfig({"hold": 33});
      final copy = (await host.copyPreset(original, "Mine"))!;
      expect(host.plugin, same(original));
      host.select(copy, 0);
      await pumpEventQueue();

      expect(PresetStore.isUserPreset(copy), isTrue);
      expect(PresetStore.isUserPreset(original), isFalse);
      expect(copy.description, "Mine");
      expect(original.description, isNot("Mine"));
      expect((copy.saveConfig()! as Map)["hold"], 33);
      final again = newHost();
      await again.load();
      expect(again.plugin!.id, copy.id);
      expect((again.plugin!.saveConfig()! as Map)["hold"], 33);
    });

    test("gets a name and a file of its own each time", () async {
      final first = await copyOfFirst();
      final second = await copyOfFirst();
      expect(second.description, "Mine 2");
      expect(second.id, isNot(first.id));
    });

    test("can be made of every built-in", () async {
      for (final preset in [...host.plugins]) {
        final copy = await host.copyPreset(preset, "${preset.description} c");
        expect(copy, isNotNull, reason: host.presetProblem);
      }
    });

    test("keeps a long or odd name to what loads", () async {
      final original = host.plugins.first;
      final long = await host.copyPreset(original, "x" * 100);
      expect(long!.description, "x" * 80);
      final odd = await host.copyPreset(original, r"A/B // $1");
      expect(odd!.description, r"A/B / / $1");
    });
  });

  test("presets are listed, and stepped through, built-ins first and "
      "each group by name", () async {
    for (final name in ["Mine 10", "mine 2", "Aardvark"]) {
      await host.copyPreset(host.plugins.first, name);
    }
    final listed = host.listedPlugins;
    final builtIn = listed.where((p) => !PresetStore.isUserPreset(p)).toList();
    expect(listed.take(builtIn.length), builtIn);
    expect(
      [for (final preset in listed.skip(builtIn.length)) preset.description],
      ["Aardvark", "mine 2", "Mine 10"],
    );

    host.select(listed.first, 0);
    for (final expected in [...listed.skip(1), listed.first]) {
      host.next();
      expect(host.plugin, same(expected));
    }
    host.previous();
    expect(host.plugin, same(listed.last));
  });

  group("The studio's backend", () {
    late AppStudioBackend backend;

    setUp(() {
      backend = AppStudioBackend(
        vis: host,
        player: host.player,
        pickPresetPath: () async => null,
        openUri: (_) {},
      );
      addTearDown(backend.dispose);
    });

    StudioDocument documentOf(PresetVisPlugin plugin) =>
        AppStudioBackend.documentOf(plugin);

    test(
      "opens a preset's code and the settings that aren't the defaults",
      () async {
        final copy = await host.copyPreset(host.plugins.first, "Mine");
        copy!.loadConfig({"hold": 33});
        final document = documentOf(copy);
        expect(document.text, copy.preset.source);
        expect(document.link, copy.id);
        expect(document.values["hold"], 33);
        expect(document.unsaved, isFalse);
        expect(document.stem, "mine");
      },
    );

    test("saves changed code and settings over the user's preset", () async {
      final copy = (await host.copyPreset(host.plugins.first, "Mine"))!;
      host.select(copy, 0);
      final document = documentOf(copy)..tracksSettings = true;
      document.code.text = document.text.replaceFirst(
        "name: Mine",
        "name: Renamed",
      );
      document.values["hold"] = 40;
      expect(document.unsaved, isTrue);
      // Nothing is the saved preset's until it is saved.
      expect(host.plugin!.description, "Mine");

      expect(await backend.save(document), isTrue);
      expect(document.unsaved, isFalse);
      expect(host.plugin!.id, copy.id);
      expect(host.plugin!.description, "Renamed");
      final again = newHost();
      await again.load();
      expect(again.plugin!.description, "Renamed");
      expect((again.plugin!.saveConfig()! as Map)["hold"], 40);
    });

    test("does not save code that doesn't load", () async {
      final copy = (await host.copyPreset(host.plugins.first, "Mine"))!;
      host.select(copy, 0);
      final document = documentOf(copy);
      document.code.text = "amped-preset 1\nname: Broken\n";

      expect(await backend.save(document), isFalse);
      expect(backend.saveProblem, isNotNull);
      expect(document.unsaved, isTrue);
      final again = newHost();
      await again.load();
      expect(again.plugin!.description, "Mine");
    });

    test("leaves settings it didn't change as Preferences made them", () async {
      final copy = (await host.copyPreset(host.plugins.first, "Mine"))!;
      host.select(copy, 0);
      final document = documentOf(copy)..tracksSettings = true;
      copy.loadConfig({"hold": 25});
      document.code.text = "${document.text}\n// A note";

      expect(await backend.save(document), isTrue);
      expect((host.plugin!.saveConfig()! as Map)["hold"], 25);
    });

    test("saves a built-in preset as a new preset of the user's", () async {
      final builtIn = host.plugins.first;
      final document = documentOf(builtIn);
      document.code.text = document.text.replaceFirst(
        RegExp(r"^name:.*$", multiLine: true),
        "name: Brand new",
      );
      final before = host.plugins.length;

      expect(await backend.save(document), isTrue);
      expect(host.plugins, hasLength(before + 1));
      final created = host.plugins.last;
      expect(PresetStore.isUserPreset(created), isTrue);
      expect(created.description, "Brand new");
      expect(host.plugins.first.description, builtIn.description);
      // Saved again, it is the same preset.
      document.code.text = "${document.text}\n// A note";
      expect(await backend.save(document), isTrue);
      expect(host.plugins, hasLength(before + 1));
    });

    test("saves under the file name the user gave it", () async {
      final copy = (await host.copyPreset(host.plugins.first, "Mine"))!;
      host.select(copy, 0);
      final document = documentOf(copy)..tracksSettings = true;
      expect(document.rename("Other file"), isTrue);
      expect(document.unsaved, isTrue);

      expect(await backend.save(document), isTrue);
      expect(document.unsaved, isFalse);
      final saved = host.plugin!;
      expect(saved.id, isNot(copy.id));
      expect(saved.id, contains("other_file"));
      // The list calls it by the name in its code, not by its file.
      expect(saved.description, "Mine");
      expect(host.plugins.where((p) => p.id == copy.id), isEmpty);
      final again = newHost();
      await again.load();
      expect(again.plugin!.id, saved.id);
    });

    test("won't take the file name of another preset", () async {
      final first = (await host.copyPreset(host.plugins.first, "First"))!;
      final second = (await host.copyPreset(host.plugins.first, "Second"))!;
      final document = documentOf(second)..tracksSettings = true;
      document.rename("first");

      expect(await backend.save(document), isFalse);
      expect(backend.saveProblem, contains("already exists"));
      expect(host.plugins.map((p) => p.id), containsAll([first.id, second.id]));
    });

    test("reads the preset in a studio link, gzipped or plain", () {
      const source = "amped-preset 1\nname: Link\n";
      String code(List<int> bytes) =>
          base64Url.encode(bytes).replaceAll("=", "");
      final zipped = code(gzip.encode(utf8.encode(source)));
      expect(
        AppStudioBackend.sourceOfLink(
          Uri.parse("amped://studio?name=x&z=$zipped"),
        ),
        source,
      );
      expect(
        AppStudioBackend.sourceOfLink(
          Uri.parse("amped://studio?source=${code(utf8.encode(source))}"),
        ),
        source,
      );
      expect(
        AppStudioBackend.sourceOfLink(Uri.parse("amped://studio")),
        isNull,
      );
      expect(
        AppStudioBackend.sourceOfLink(Uri.parse("amped://studio?z=%25%25")),
        isNull,
      );
      // A small link that unpacks to far more than a preset can be.
      final bomb = code(gzip.encode(Uint8List(32 * 1024 * 1024)));
      expect(
        AppStudioBackend.sourceOfLink(Uri.parse("amped://studio?z=$bomb")),
        isNull,
      );
    });

    test("reads the settings in a studio link", () {
      String code(String json) =>
          base64Url.encode(utf8.encode(json)).replaceAll("=", "");
      expect(
        AppStudioBackend.settingsOfLink(
          Uri.parse("amped://studio?c=${code('{"glow":40}')}"),
        ),
        {"glow": 40},
      );
      for (final bad in [
        "",
        "?c=%25%25",
        "?c=${code('[1]')}",
        "?c=${code('{"a":"b"}')}",
      ]) {
        expect(
          AppStudioBackend.settingsOfLink(Uri.parse("amped://studio$bad")),
          isEmpty,
          reason: bad,
        );
      }
    });

    test("opens an outside preset with its settings", () async {
      final controller = StudioController(backend: backend);
      addTearDown(controller.dispose);
      backend.openSource(
        "Set",
        'amped-preset 1\nname: Set\nslider glow "Glow" 0..100 = 10\n'
            "[shape s]\npoints: 4\n",
        values: {"glow": 40},
      );
      await pumpEventQueue();
      expect(controller.active!.document.values, {"glow": 40});
    });

    test("opens a preset sent from outside in a tab of its own", () async {
      final controller = StudioController(backend: backend);
      addTearDown(controller.dispose);
      backend.openSource("From the web", "amped-preset 1\nname: Web\n");
      await pumpEventQueue();
      expect(controller.sessions, hasLength(1));
      expect(controller.active!.document.label, "From the web.ampvis");
    });

    test(
      "lists the presets, the user's first under their own heading",
      () async {
        await host.copyPreset(host.plugins.first, "Mine");
        final groups = backend.presets;
        expect(groups.first.title, "Your presets");
        expect(groups.first.items.single.name, "Mine");
        expect(groups.last.items, hasLength(host.plugins.length - 1));
      },
    );
  });

  test("the language's reference comes with the app", () async {
    expect(
      await rootBundle.loadString(
        "packages/amped_preset/doc/preset-language.md",
      ),
      contains("## Controls"),
    );
  });
}
