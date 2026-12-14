import "dart:io";
import "dart:ui";

import "package:amped_skin/amped_skin.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

import "amped_modern_skin.dart";

final class _Base extends Skin {
  _Base(super.info);

  @override
  bool hasModernLook(SkinWindow window) => false;

  @override
  bool get ownsNotifier => true;

  @override
  List<List<Offset>>? shape(SkinWindow window) => const [
    [Offset.zero],
  ];

  @override
  Size? get mainSize => const Size(1, 2);
}

class _Storage implements SkinStorage {
  final Map<String, Object> values = {};

  @override
  Iterable<String> get keys => values.keys;

  @override
  bool? getBool(String key) => values[key] as bool?;

  @override
  String? getString(String key) => values[key] as String?;

  @override
  List<String>? getStringList(String key) => values[key] as List<String>?;

  @override
  void setBool(String key, {required bool value}) => values[key] = value;

  @override
  void setString(String key, String value) => values[key] = value;

  @override
  void setStringList(String key, List<String> value) => values[key] = value;

  @override
  void remove(String key) => values.remove(key);
}

void main() {
  late WasabiSkinData data;
  const info = SkinInfo(name: "Test Modern", format: SkinFormat.wasabi);

  late WasabiSkinData synthetic;

  setUpAll(() async {
    data = await WasabiSkinData.load(ampedModern);
    final dir = Directory.systemTemp.createTempSync("modern_skin_synth");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/skin.xml").writeAsStringSync('''
<WinampAbstractionLayer version="1.0">
<skininfo><name>Synthetic</name></skininfo>
<container id="main" name="Main" default_visible="1">
  <layout id="normal" w="200" h="100" linkwidth="shade"/>
  <layout id="shade" w="200" h="20"/>
</container>
<container id="pledit" name="Playlist" default_visible="1">
  <layout id="normal" w="100" h="100" minimum_w="50" maximum_w="300"/>
</container>
<container id="skin_prefs" name="Preferences" default_visible="1">
  <layout id="normal" w="80" h="80"/>
</container>
<container id="extra_panel" name="Extra Panel" default_visible="1">
  <layout id="normal" w="80" h="80"/>
</container>
<container id="the_readme" name="Readme" default_visible="1">
  <layout id="normal" w="80" h="80"/>
</container>
</WinampAbstractionLayer>''');
    synthetic = await WasabiSkinData.load(dir);
  });

  ModernSkin buildSynth(_Storage storage) =>
      ModernSkin(info, synthetic, _Base(info), storage);

  ModernSkin build(_Storage storage) =>
      ModernSkin(info, data, _Base(info), storage);

  test("has a modern look for the main window and falls back for shape", () {
    final skin = build(_Storage());
    expect(skin.hasModernLook(SkinWindow.main), isTrue);
    expect(skin.layout(SkinWindow.main), isNotNull);
    expect(skin.mainSize, isNull);
    expect(skin.base, isA<_Base>());
    expect(skin.name, "Test Modern");
  });

  test("windows lists the skin's own extra windows in slots", () {
    final skin = buildSynth(_Storage());
    final windows = skin.windows;
    expect(windows, isNotEmpty);
    for (final (window, container) in windows) {
      expect(window.isExtra, isTrue);
      expect(skin.container(window), same(container));
      expect(skin.windowForContainer(container.id.toUpperCase()), window);
    }
    expect(skin.windowForContainer("no-such-container"), isNull);
    expect(skin.container(SkinWindow.pl)?.id, "pledit");
    expect(skin.container(SkinWindow.extras.last), isNull);
  });

  test("windows without a container have no layout or modern look", () {
    final skin = build(_Storage());
    for (final window in SkinWindow.values) {
      if (skin.container(window) == null) {
        expect(skin.layout(window), isNull);
        expect(skin.hasModernLook(window), isFalse);
      }
    }
  });

  test("shape comes from the base for a window with no layout", () {
    final skin = build(_Storage());
    final missing = SkinWindow.values.where(
      (w) => skin.layout(w) == null,
    );
    if (missing.isNotEmpty) {
      expect(skin.shape(missing.first), isNotNull);
    }
    final shape = skin.shape(SkinWindow.main);
    expect(shape == null || shape.isNotEmpty, isTrue);
  });

  test("panels open with the skin unless they are only readme or settings", () {
    final skin = buildSynth(_Storage());
    final byId = {for (final (_, c) in skin.windows) c.id: c};
    expect(skin.isExtraOpen(byId["extra_panel"]!), isTrue);
    expect(skin.isExtraOpen(byId["skin_prefs"]!), isFalse);
    expect(skin.isExtraOpen(byId["the_readme"]!), isFalse);
  });

  test("setExtraOpen remembers and restores the open state", () {
    final storage = _Storage();
    final skin = buildSynth(storage);
    final container = skin.windows
        .firstWhere((w) => w.$2.id == "skin_prefs")
        .$2;
    expect(skin.setExtraOpen(container, true), isTrue);
    expect(skin.setExtraOpen(container, true), isFalse);
    expect(skin.isExtraOpen(container), isTrue);
    expect(storage.keys, contains("amped.extra_open.Test Modern/skin_prefs"));

    final again = buildSynth(storage);
    expect(again.isExtraOpen(container), isTrue);
    again.setExtraOpen(container, false);
    expect(buildSynth(storage).isExtraOpen(container), isFalse);
  });

  test("choose, restore and unchoose a layout", () {
    final storage = _Storage();
    final skin = build(storage);
    final main = skin.container(SkinWindow.main)!;
    final layout = main.layouts.last;
    skin.choose(main, layout);
    expect(skin.layout(SkinWindow.main), same(layout));
    expect(build(storage).layout(SkinWindow.main), same(layout));
    expect(skin.unchoose(main), isTrue);
    expect(skin.unchoose(main), isFalse);
    expect(storage.keys.where((k) => k.contains("modern_layout")), isEmpty);
  });

  test("a shaded main window uses its shade layout", () {
    final skin = buildSynth(_Storage());
    expect(skin.layout(SkinWindow.main)!.id, "normal");
    skin.followShades((window) => window == SkinWindow.main);
    expect(skin.layout(SkinWindow.main)!.id, "shade");
    expect(skin.layout(SkinWindow.pl)!.id, "normal");
  });

  test("notifier layout follows the layout the script showed", () {
    final skin = build(_Storage());
    final notifier = skin.container(SkinWindow.notifier);
    if (notifier == null) {
      expect(skin.ownsNotifier, isTrue);
      return;
    }
    expect(skin.layout(SkinWindow.notifier), isNotNull);
    skin.notifierLayout = notifier.layouts.last.id;
    expect(skin.layout(SkinWindow.notifier), isNotNull);
    expect(skin.ownsNotifier, data.scripts.isEmpty);
  });

  test(
    "resizeLayout stores the size, clampSize bounds it, restore reads it",
    () {
      final storage = _Storage();
      final skin = build(storage);
      final main = skin.container(SkinWindow.main)!;
      final layout = skin.layout(SkinWindow.main)!;
      final clamped = skin.clampSize(layout, const Size(1, 1e9));
      expect(clamped.width, greaterThanOrEqualTo(16));
      expect(clamped.height, lessThanOrEqualTo(8000));
      skin.resizeLayout(main, layout, const Size(500, 300));
      expect(layout.root["w"], "500");
      expect(layout.root["h"], "300");
      expect(
        storage.getStringList(
          "wasabi.size.Test Modern.${main.id}.${layout.id}",
        ),
        ["500", "300"],
      );
      layout.root.attributes
        ..["w"] = "1"
        ..["h"] = "1";
      skin.restoreSizes();
      expect(layout.root["w"], "500");
      expect(layout.root["h"], "300");
    },
  );

  test("linked layouts take the resized width unless unlinked", () {
    final skin = buildSynth(_Storage());
    final main = skin.container(SkinWindow.main)!;
    final normal = main.layout("normal")!;
    final shade = main.layout("shade")!;
    skin.resizeLayout(main, normal, const Size(333, 222));
    expect(shade.root["w"], "333");
    expect(shade.root["h"], "20");
    shade.root.attributes["unlinked"] = "1";
    skin.resizeLayout(main, normal, const Size(444, 222));
    expect(shade.root["w"], "333");
  });

  test("clampSize honors a layout's minimum and maximum", () {
    final skin = buildSynth(_Storage());
    final layout = skin.layout(SkinWindow.pl)!;
    expect(skin.clampSize(layout, const Size(10, 5)), const Size(50, 16));
    expect(skin.clampSize(layout, const Size(999, 90.4)), const Size(300, 90));
  });

  test("settingsWindow finds the preferences panel", () {
    final skin = buildSynth(_Storage());
    expect(skin.settingsWindow!.$2.id, "skin_prefs");
  });

  test("shape comes from the base when the window has no layout", () {
    final skin = buildSynth(_Storage());
    expect(skin.shape(SkinWindow.extras.last), isNotNull);
    expect(skin.mainSize, isNull);
  });
}
