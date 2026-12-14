import "dart:io";

import "package:amped_preset/amped_preset.dart";
import "package:test/test.dart";

PresetVisPlugin _plugin(String name) => PresetVisPlugin.parse(
  name,
  File("assets/visualizers/$name.ampvis").readAsStringSync(),
);

void main() {
  test("every bundled preset has a file and parses", () {
    for (final name in bundledPresets) {
      expect(File("assets/visualizers/$name.ampvis").existsSync(), isTrue);
      expect(_plugin(name).description, isNotEmpty);
    }
  });

  test("a preset's controls become settings that read and write them", () {
    final module = _plugin("shapeshifter").modules.single;
    final settings = module.settings;
    final choice = settings.whereType<VisChoiceSetting>().first;
    expect(choice.options, ["Drifting", "Reef", "Furnace", "Northern"]);
    choice.onChanged(2);
    expect(choice.value(), 2);
    final slider = settings.whereType<VisSliderSetting>().first;
    expect(slider.minLabel, "${slider.min}");
    expect(slider.maxLabel, "${slider.max}");
    slider.onChanged(slider.max);
    expect(slider.value(), slider.max);
    final toggle = settings.whereType<VisToggleSetting>().first;
    toggle.onChanged(false);
    expect(toggle.value(), isFalse);
    toggle.onChanged(true);
    expect(toggle.value(), isTrue);

    final color = _plugin(
      "harbor_lights",
    ).modules.single.settings.whereType<VisColorSetting>().first;
    final initial = color.value();
    color.onChanged(0x123456);
    expect(color.value(), 0x123456);
    color.onDefault();
    expect(color.value(), initial);
  });

  test("a saved configuration restores and ignores what does not fit", () {
    final plugin = _plugin("shapeshifter");
    final settings = plugin.modules.single.settings;
    (settings.whereType<VisChoiceSetting>().first).onChanged(3);
    final saved = plugin.saveConfig()! as Map;
    expect(saved.containsKey(PresetVisPlugin.titleKey), isTrue);

    final fresh = _plugin("shapeshifter");
    fresh.loadConfig(saved);
    expect(fresh.saveConfig(), saved);
    fresh.loadConfig("not a map");
    expect(fresh.saveConfig(), saved);
    fresh.loadConfig({
      for (final key in saved.keys) key: "wrong type",
    });
    final reset = fresh.saveConfig()! as Map;
    expect(reset[PresetVisPlugin.titleKey], isA<bool>());
    expect(plugin.overBudget, isFalse);
  });

  test(
    "the demo sound is two equal channels of eight bars, the same each time",
    () {
      final sound = demoSignal();
      expect(sound.left.length, sound.right.length);
      expect(sound.seconds, closeTo(16, 0.01));
      expect(sound.sampleRate, 44100);
      expect(sound.left.any((v) => v != 0), isTrue);
      expect(sound.left.every((v) => v.abs() <= 1.5), isTrue);
      final again = demoSignal();
      expect(again.left.sublist(0, 1000), sound.left.sublist(0, 1000));
      expect(
        List.generate(
          2000,
          (i) => sound.left[i * 100] - sound.right[i * 100],
        ).any((d) => d != 0),
        isTrue,
      );
    },
  );
}
