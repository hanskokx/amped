import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_skins/src/classes/store_skin_storage.dart";
import "package:amped_skins/src/services/skin_color_themes.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "support/skins_host.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l = lookupAppLocalizations(const Locale("en"));

  group("the Skins menu", () {
    late Directory temp;
    late TestSkinsHost host;
    late WasabiPreviewHost wasabi;
    final log = <String>[];

    setUp(() async {
      temp = Directory.systemTemp.createTempSync("amped_skins_menu");
      host = await TestSkinsHost.create(temp);
      wasabi = WasabiPreviewHost(title: "Menu");
      log.clear();
    });
    tearDown(() {
      host.skins.dispose();
      temp.deleteSync(recursive: true);
    });

    List<NativeMenuItem> build() => SkinsMenu.items(
      localizations: l,
      skins: host.skins,
      skin: host.skins.current,
      wasabi: wasabi,
      onOpenBrowser: () => log.add("browser"),
      onOpenOnlineBrowser: () => log.add("online"),
    );

    test("opens the browsers and lists the skins, the active one checked", () {
      final items = build();
      expect(items[0].label, l.skinBrowser);
      expect(items[0].shortcut, "Alt+S");
      expect(items[1].label, l.onlineSkinBrowser);
      expect(items[2].separator, isTrue);

      items[0].onSelected!();
      items[1].onSelected!();
      expect(log, ["browser", "online"]);

      final skins = items.skip(3).take(host.skins.skins.length).toList();
      expect(
        [for (final s in skins) s.label],
        [
          for (final s in host.skins.sortedSkins) s.name,
        ],
      );
      expect(
        [
          for (final s in skins)
            if (s.checked) s.label,
        ],
        [host.skins.active.name],
      );
    });

    test("choosing a skin puts it on", () async {
      final classic = build().firstWhere((i) => i.label == "Amped Classic");
      await (classic.onSelected!() as Future<void>);
      expect(host.skins.active.name, "Amped Classic");
    });

    test("a modern skin with color themes lists them below the skins", () {
      final items = build();
      final themes = items.firstWhere((i) => i.label == l.colorThemes);
      final names = host.skins.current.wasabi!.colorThemes.names;
      expect(names.length, greaterThan(1));
      final entries = themes.children.where((c) => !c.separator).toList();
      expect([for (final e in entries.take(names.length)) e.label], names);
      expect(
        entries.where((e) => e.checked && e.label != l.shareColorThemes),
        hasLength(1),
      );

      // Picking one remembers it for the skin.
      final other = entries.firstWhere((e) => !e.checked);
      other.onSelected!();
      expect(
        wasabi.readPrivate(wasabiColorThemesSection, host.skins.active.name),
        other.label,
      );

      // Sharing starts on and is switched off from the menu.
      final share = themes.children.firstWhere(
        (c) => c.label == l.shareColorThemes,
      );
      expect(share.checkable, isTrue);
      expect(share.checked, isTrue);
      share.onSelected!();
      expect(wasabiSharesColorTheme(wasabi), isFalse);
    });

    test("a classic skin has no color themes in the menu", () async {
      await host.skins.apply(skinNamed(host, "Amped Classic"));
      expect(
        SkinsMenu.colorThemes(
          localizations: l,
          skin: host.skins.current,
          wasabi: wasabi,
        ),
        isEmpty,
      );
      expect(host.skins.current.wasabi, isNull);
      expect(host.skins.current.windows, isEmpty);
      expect(host.skins.current.settingsWindow, isNull);
      expect(host.skins.current.modern, isNull);
      expect(host.skins.current.classicData, isNotNull);
    });
  });

  group("a modern skin's views", () {
    test("expose its windows and settings window", () async {
      final temp = Directory.systemTemp.createTempSync("amped_skins_views");
      addTearDown(() => temp.deleteSync(recursive: true));
      final host = await TestSkinsHost.create(temp);
      addTearDown(host.skins.dispose);
      final skin = host.skins.current;
      expect(skin.modern, isNotNull);
      expect(skin.wasabi, same(skin.modern!.data));
      expect(skin.windows, skin.modern!.windows);
      expect(skin.settingsWindow, skin.modern!.settingsWindow);
      expect(skin.classicData, isNotNull);
    });
  });

  group("the color themes a skin remembers", () {
    late MemoryKeyValueStore store;
    late SkinColorThemes themes;

    setUp(() {
      store = MemoryKeyValueStore();
      themes = SkinColorThemes(store);
    });

    test("nothing is saved at first", () async {
      expect(await themes.savedTheme("Skin"), isNull);
      expect(await themes.savedCustomThemes("Skin"), isEmpty);
    });

    test("the theme and the user's own themes come back as saved", () async {
      final mine = WasabiGammaSet(
        "Mine",
        custom: true,
      )..general = const WasabiGammaGroup(id: "General", red: 100, boost: true);
      await themes.persist("Skin", theme: "Mine", customs: [mine]);

      expect(await themes.savedTheme("Skin"), "Mine");
      final back = await themes.savedCustomThemes("Skin");
      expect(back.map((s) => s.name), ["Mine"]);
      expect(back.single.custom, isTrue);
      expect(back.single.general.red, 100);
      expect(back.single.general.boost, isTrue);
      expect(await themes.savedCustomThemes("Other"), isEmpty);
      expect(SkinColorThemes.themeKey("Skin"), contains("Skin"));
    });

    test("a skin keeps its own theme when themes are not shared", () async {
      await themes.persist("A", theme: "Red", customs: const []);
      await themes.persist("B", theme: "Blue", customs: const []);
      // Shared: the last one chosen is what every skin starts with.
      expect(await themes.savedTheme("A"), "Blue");

      await store.setString(
        wasabiPrivateKey(wasabiColorThemesSection, wasabiShareColorThemeKey),
        "0",
      );
      expect(await themes.savedTheme("A"), "Red");
      expect(await themes.savedTheme("B"), "Blue");
    });

    test("saved themes that are not a list are ignored", () async {
      await store.setString("amped.custom_color_themes.Skin", "{}");
      expect(await themes.savedCustomThemes("Skin"), isEmpty);
      await store.setString("amped.custom_color_themes.Skin", "not json");
      expect(await themes.savedCustomThemes("Skin"), isEmpty);
    });
  });

  group("what a skin remembers", () {
    test("reads and writes the app's settings", () async {
      final store = MemoryKeyValueStore();
      final storage = StoreSkinStorage(store);
      storage
        ..setBool("flag", value: true)
        ..setString("name", "x")
        ..setStringList("list", ["a", "b"]);
      await Future<void>.delayed(Duration.zero);

      expect(storage.getBool("flag"), isTrue);
      expect(storage.getString("name"), "x");
      expect(storage.getStringList("list"), ["a", "b"]);
      expect(storage.keys, containsAll(["flag", "name", "list"]));

      storage.remove("name");
      await Future<void>.delayed(Duration.zero);
      expect(storage.getString("name"), isNull);
    });
  });

  group("the idle tracker", () {
    test("is idle once nothing has happened for the quiet time", () {
      var now = DateTime(2026);
      final tracker = InputIdleTracker(
        quiet: const Duration(seconds: 3),
        now: () => now,
      );
      expect(tracker.isIdle, isTrue);
      tracker.touch();
      expect(tracker.isIdle, isFalse);
      now = now.add(const Duration(seconds: 2));
      expect(tracker.isIdle, isFalse);
      now = now.add(const Duration(seconds: 1));
      expect(tracker.isIdle, isTrue);
    });

    test("a pointer or key event counts as use, and waiting ends", () async {
      var now = DateTime(2026);
      final tracker = InputIdleTracker(
        quiet: const Duration(seconds: 3),
        poll: const Duration(milliseconds: 5),
        now: () => now,
      )..start();
      tracker.start();

      WidgetsBinding.instance.handlePointerEvent(
        const PointerDownEvent(position: Offset(1, 1)),
      );
      expect(tracker.isIdle, isFalse);
      WidgetsBinding.instance.handlePointerEvent(
        const PointerUpEvent(position: Offset(1, 1)),
      );

      var done = false;
      final waiting = tracker.whenIdle().then((_) => done = true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(done, isFalse);
      now = now.add(const Duration(seconds: 4));
      await waiting;
      expect(done, isTrue);
    });
  });
}
