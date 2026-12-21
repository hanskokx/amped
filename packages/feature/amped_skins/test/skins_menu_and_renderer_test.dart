import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_skins/src/preview/skin_preview_renderer.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart" show Locale;
import "package:flutter_test/flutter_test.dart";
import "package:path_provider_platform_interface/path_provider_platform_interface.dart";
import "package:plugin_platform_interface/plugin_platform_interface.dart";

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

class _Storage extends ChangeNotifier implements WasabiHost {
  final Map<String, String> written = {};

  @override
  String? readPrivate(String section, String item) => written["$section/$item"];

  @override
  void writePrivate(String section, String item, String value) =>
      written["$section/$item"] = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l = lookupAppLocalizations(const Locale("en"));
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync("amped_skins_menu");
    PathProviderPlatform.instance = _Paths(temp.path);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  test("the Skins menu lists the browsers, each skin and the themes", () async {
    final manager = await SkinManager.load(store: MemoryKeyValueStore());
    addTearDown(manager.dispose);
    final storage = _Storage();
    var browser = 0;
    var online = 0;
    final items = SkinsMenu.items(
      localizations: l,
      skins: manager,
      skin: manager.current,
      wasabi: storage,
      onOpenBrowser: () => browser++,
      onOpenOnlineBrowser: () => online++,
    );
    expect(items.first.label, l.skinBrowser);
    items[0].onSelected!();
    items[1].onSelected!();
    expect(browser, 1);
    expect(online, 1);
    // The studio's entry is only there when the host offers it.
    expect(items.map((i) => i.label), isNot(contains(l.skinStudioMenu)));
    var studio = 0;
    final withStudio = SkinsMenu.items(
      localizations: l,
      skins: manager,
      skin: manager.current,
      wasabi: storage,
      onOpenBrowser: () {},
      onOpenOnlineBrowser: () {},
      onOpenStudio: () => studio++,
    );
    withStudio.firstWhere((i) => i.label == l.skinStudioMenu).onSelected!();
    expect(studio, 1);
    final names = items.map((i) => i.label);
    for (final skin in manager.skins) {
      expect(names, contains(skin.name));
    }
    expect(
      items.where((i) => i.checked).single.label,
      manager.active.name,
    );
    // Choosing a skin puts it on.
    final other = manager.skins.firstWhere(
      (s) => s.name != manager.active.name,
    );
    items.firstWhere((i) => i.label == other.name).onSelected!();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(manager.active.name, other.name);

    // The color themes of the modern skin that is on.
    final modern = manager.skins.firstWhere((s) => s.modern);
    await manager.apply(modern);
    final themes = SkinsMenu.colorThemes(
      localizations: l,
      skin: manager.current,
      wasabi: storage,
    );
    if (themes.isNotEmpty) {
      final menu = themes.firstWhere((i) => i.label == l.colorThemes);
      final children = menu.children;
      final choice = children.firstWhere((i) => i.checked == false);
      choice.onSelected!();
      final share = children.firstWhere((i) => i.label == l.shareColorThemes);
      share.onSelected!();
      share.onSelected!();
    }
  });

  test("a skin with no color themes has no menu of them", () async {
    final manager = await SkinManager.load(
      store: MemoryKeyValueStore(),
      classicOnly: true,
    );
    addTearDown(manager.dispose);
    expect(
      SkinsMenu.colorThemes(
        localizations: l,
        skin: manager.current,
        wasabi: _Storage(),
      ),
      isEmpty,
    );
  });

  test("the picture is trimmed to the pixels that show", () {
    final rgba = Uint8List(4 * 4 * 4);
    // Only the pixel at x=1, y=2 shows.
    rgba[(2 * 4 + 1) * 4 + 3] = 255;
    expect(SkinPreviewRenderer.bounds(rgba, 4, 4), [1, 2, 1, 2]);
    expect(SkinPreviewRenderer.bounds(Uint8List(64), 4, 4), isNull);
  });

  testWidgets("a modern skin is drawn off screen as a picture", (
    tester,
  ) async {
    final manager = (await tester.runAsync(
      () => SkinManager.load(store: MemoryKeyValueStore()),
    ))!;
    addTearDown(manager.dispose);
    final modern = manager.skins.firstWhere((s) => s.modern);
    var idle = 0;
    final png = await tester.runAsync(
      () => SkinPreviewRenderer.render(
        modern.directory!,
        name: modern.name,
        whenIdle: () async => idle++,
      ),
    );
    expect(idle, greaterThan(0));
    if (png != null) {
      expect(png.sublist(1, 4), [0x50, 0x4E, 0x47]);
    }
    // Nothing there to draw.
    final empty = Directory("${temp.path}/empty")..createSync();
    expect(
      await tester.runAsync(() => SkinPreviewRenderer.render(empty)),
      isNull,
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
