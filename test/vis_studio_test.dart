import "dart:io";

import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped/src/vis/preset_code_editor.dart";
import "package:amped/src/vis/preset_store.dart";
import "package:amped/src/vis/vis_host.dart";
import "package:amped/src/vis/vis_studio.dart";
import "package:amped/src/vis/vis_studio_page.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late VisHost host;

  PresetStore store() => PresetStore(
    folder: () async => Directory("${temp.path}/presets"),
  );

  VisHost newHost() {
    final host = VisHost(
      PlayerState(engine: AudioEngine()),
      presets: store(),
    );
    addTearDown(host.dispose);
    return host;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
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

  group("The studio", () {
    test("saves changed code and settings over the user's preset", () async {
      final copy = await copyOfFirst();
      final studio = VisStudio(vis: host, preset: copy);
      addTearDown(studio.dispose);
      expect(studio.dirty, isFalse);

      studio.replaceText(
        studio.code.text.replaceFirst("name: Mine", "name: Renamed"),
      );
      studio.working.loadConfig({"hold": 40});
      studio.settingsChanged();
      expect(studio.dirty, isTrue);
      // Nothing is the saved preset's until it is saved.
      expect(host.plugin!.description, "Mine");

      expect(await studio.save(), isTrue);
      expect(studio.dirty, isFalse);
      expect(host.plugin!.id, copy.id);
      expect(host.plugin!.description, "Renamed");
      final again = newHost();
      await again.load();
      expect(again.plugin!.description, "Renamed");
      expect((again.plugin!.saveConfig()! as Map)["hold"], 40);
    });

    test("does not save code that doesn't load", () async {
      final copy = await copyOfFirst();
      final studio = VisStudio(vis: host, preset: copy);
      addTearDown(studio.dispose);
      studio.replaceText("amped-preset 1\nname: Broken\n");

      expect(await studio.save(), isFalse);
      expect(studio.error, isNotNull);
      expect(studio.working.description, "Mine");
      final again = newHost();
      await again.load();
      expect(again.plugin!.description, "Mine");
    });

    test("leaves settings it didn't change as Preferences made them", () async {
      final copy = await copyOfFirst();
      final studio = VisStudio(vis: host, preset: copy);
      addTearDown(studio.dispose);
      copy.loadConfig({"hold": 25});
      studio.replaceText("${studio.code.text}\n// A note");

      await studio.save();
      expect((host.plugin!.saveConfig()! as Map)["hold"], 25);
    });

    test("asks before leaving unsaved changes", () async {
      final copy = await copyOfFirst();
      final studio = VisStudio(vis: host, preset: copy);
      addTearDown(studio.dispose);
      var left = 0;
      studio.leave(() => left++);
      expect(left, 1);

      studio.replaceText("${studio.code.text}\n// A note");
      studio.leave(() => left++);
      expect(studio.asking, isTrue);
      await studio.answer(VisStudioAnswer.cancel);
      expect(left, 1);
      expect(studio.dirty, isTrue);

      studio.leave(() => left++);
      await studio.answer(VisStudioAnswer.discard);
      expect(left, 2);
      expect(studio.dirty, isFalse);
    });
  });

  group("The code editor", () {
    TextEditingValue at(String text, [int? offset]) => TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset ?? text.length),
    );

    test("indents a new line, further after a block's start", () {
      expect(PresetCodeController.newLine(at("  a = 1")).text, "  a = 1\n  ");
      expect(
        PresetCodeController.newLine(at("repeat 3")).text,
        "repeat 3\n  ",
      );
    });

    test("indents and outdents the selected lines", () {
      final shifted = PresetCodeController.tab(
        const TextEditingValue(
          text: "a\nb",
          selection: TextSelection(baseOffset: 0, extentOffset: 3),
        ),
      );
      expect(shifted.text, "  a\n  b");
      expect(PresetCodeController.tab(shifted, back: true).text, "a\nb");
    });
  });

  test("the language's reference comes with the app", () async {
    expect(
      await rootBundle.loadString(visReferenceAsset),
      contains("## Controls"),
    );
  });
}
