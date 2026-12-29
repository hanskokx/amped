import "dart:io";
import "dart:typed_data";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_skins/src/generated/skins_localizations.dart";
import "package:amped_skins/src/screens/skins_pages.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:archive/archive.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:path_provider_platform_interface/path_provider_platform_interface.dart";
import "package:plugin_platform_interface/plugin_platform_interface.dart";

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

class _Storage extends ChangeNotifier implements WasabiHost {
  @override
  String? readPrivate(String section, String item) => null;

  @override
  void writePrivate(String section, String item, String value) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Host extends ChangeNotifier implements SkinsPreferencesHost {
  _Host(this.skins, this.previewer);

  @override
  final SkinManager skins;

  @override
  final SkinPreviewer previewer;

  int closed = 0;

  @override
  String optionLabel(String label) => label;

  @override
  WasabiHost get wasabiStorage => _Storage();

  @override
  WasabiScriptRuntime? get scripts => null;

  @override
  Skin get skin => skins.current;

  final Set<SkinWindow> open = {};

  @override
  bool isOpen(SkinWindow window) => open.contains(window);

  @override
  void setOpen(SkinWindow window, bool value) {
    value ? open.add(window) : open.remove(window);
    notifyListeners();
  }

  @override
  void reportSkin(String name, {Uri? link}) {}

  @override
  void close() => closed++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile.bytes(key, value));
  }
  return ZipEncoder().encodeBytes(archive);
}

List<int> _bmp() {
  final out = Uint8List(58);
  ByteData.sublistView(out)
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(2, out.length, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, 1, Endian.little)
    ..setInt32(22, 1, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little);
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupSkinsLocalizations(const Locale("en"));
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync("amped_skins_browser");
    PathProviderPlatform.instance = _Paths(temp.path);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Future<(_Host, SkinManager, List<int>)> pump(
    WidgetTester tester, {
    Future<void> Function()? onAdd,
  }) async {
    final registry = await tester.runAsync(() => SkinRegistry.load(temp));
    final manager = (await tester.runAsync(
      () => SkinManager.load(store: MemoryKeyValueStore()),
    ))!;
    addTearDown(manager.dispose);
    await tester.runAsync(() async {
      await manager.importArchive(
        _zip({"Folder/Main.bmp": _bmp()}),
        fileName: "Mine.wsz",
      );
      await manager.importArchive(
        _zip({"Folder/Main.bmp": _bmp()}),
        fileName: "Other.wsz",
      );
    });
    final host = _Host(
      manager,
      SkinPreviewer(registry!, SkinManager.defaultFormats),
    );
    final added = <int>[];
    tester.view
      ..physicalSize = const Size(1000, 1000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          SkinsLocalizations.delegate,
        ],
        home: Scaffold(
          body: SkinsBrowserPage(
            host: host,
            onAddSkin: onAdd ?? () async => added.add(1),
          ),
        ),
      ),
    );
    await tester.pump();
    return (host, manager, added);
  }

  testWidgets("a skin picked is only previewed until it is applied", (
    tester,
  ) async {
    final (host, manager, _) = await pump(tester);
    final before = manager.active.name;
    expect(before, "Other");
    expect(find.text("Mine"), findsOneWidget);
    expect(find.text("Other"), findsOneWidget);
    // Nothing differs from what is on, so there is nothing to apply.
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, l10n.applyAction),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text("Mine"));
    await tester.pump();
    expect(manager.active.name, before);
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(OutlinedButton, l10n.applyAction));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    expect(manager.active.name, "Mine");
    expect(host.closed, 0);
  });

  testWidgets("OK applies and closes, Cancel only closes", (tester) async {
    final (host, manager, _) = await pump(tester);
    expect(manager.active.name, "Other");
    await tester.tap(find.text("Mine"));
    await tester.pump();
    await tester.tap(find.widgetWithText(OutlinedButton, l.cancel));
    await tester.pump();
    expect(host.closed, 1);
    expect(manager.active.name, "Other");
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, l.ok));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    expect(host.closed, 2);
    expect(manager.active.name, "Mine");
  });

  testWidgets("a skin is removed after confirming, and not before", (
    tester,
  ) async {
    final (_, manager, _) = await pump(tester);
    final bin = find.byIcon(Icons.delete_outline);
    expect(bin, findsWidgets);
    await tester.tap(bin.first);
    await tester.pump();
    await tester.tap(find.widgetWithText(TextButton, l.cancel));
    await tester.pump();
    expect(
      manager.skins.where((s) => s.name == "Mine" || s.name == "Other"),
      hasLength(2),
    );
    await tester.tap(bin.first);
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, l.removeAction));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    expect(
      manager.skins.where((s) => s.name == "Mine" || s.name == "Other"),
      hasLength(1),
    );
  });

  testWidgets("the drop target asks to add skins", (tester) async {
    final (_, _, added) = await pump(tester);
    await tester.tap(find.text("Import skin…"));
    await tester.pump();
    expect(added, [1]);
  });

  testWidgets("the settings tab of a classic skin cannot be opened", (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text(l10n.modernSettings));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ModernSettingsTab), findsNothing);
  });

  testWidgets("a modern skin has options and color themes to set up", (
    tester,
  ) async {
    final (host, manager, _) = await pump(tester);
    final modern = manager.sortedSkins.firstWhere((s) => s.modern);
    // The skin loads on its own and the themes save, in real time.
    await tester.runAsync(() async {
      Future<void> tick([int n = 3]) async {
        for (var i = 0; i < n; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await tester.tap(find.text(modern.name).first);
      await tick(30);
      await tester.tap(find.text(l10n.modernSettings));
      for (var i = 0; i < 40; i++) {
        await tick(1);
        if (find.text(l10n.modernSettingsColorThemes).evaluate().isNotEmpty)
          break;
      }
      expect(find.byType(ModernSettingsTab), findsOneWidget);
      // Options: switch one on and off.
      final options = find.byType(CheckboxListTile);
      if (options.evaluate().isNotEmpty) {
        // The page is still sliding in from the tab view, and a viewport
        // does not route taps into a page that is still moving: wait until
        // the tiles are hit-testable, or the taps below miss them.
        for (var i = 0; i < 40; i++) {
          if (options.hitTestable().evaluate().isNotEmpty) break;
          await tick(1);
        }
        await tester.tap(options.first);
        await tick();
        await tester.tap(options.first);
        await tick();
      }
      // Color themes: pick, clone, edit, delete.
      await tester.tap(find.text(l10n.modernSettingsColorThemes));
      await tick(6);
      final tiles = find.byType(ColorThemeTile);
      expect(tiles, findsWidgets);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      if (tiles.evaluate().length > 1) {
        await tester.tap(tiles.at(1));
        await tick();
      }
      await mouse.moveTo(tester.getCenter(tiles.first));
      await tick(1);
      final clone = find.byIcon(Icons.copy_outlined);
      expect(clone, findsWidgets);
      await tester.tap(clone.first);
      await tick(5);
      await tester.tap(find.widgetWithText(FilledButton, l.ok).last);
      await tick(8);
      // The new theme is the user's own: its sliders are shown.
      final sliders = find.byType(Slider);
      expect(sliders, findsWidgets);
      for (var i = 0; i < sliders.evaluate().length; i++) {
        await tester.drag(sliders.at(i), const Offset(20, 0));
        await tick(1);
      }
      final gray = find.byType(DropdownButton<dynamic>);
      if (gray.evaluate().isNotEmpty) {
        await tester.tap(gray.first);
        await tick(3);
        await tester.tap(find.text(l10n.colorThemeGrayAverage).last);
        await tick(3);
      }
      final boost = find.byType(FilterChip);
      if (boost.evaluate().isNotEmpty) {
        await tester.tap(boost.first);
        await tick();
      }
      final custom = find.text(l10n.colorThemeCustom);
      if (custom.evaluate().isNotEmpty) {
        await mouse.moveTo(tester.getCenter(custom.first));
        await tick(1);
        final bin = find.byIcon(Icons.delete_outline);
        if (bin.evaluate().isNotEmpty) {
          await tester.tap(bin.last);
          await tick(4);
        }
      }
      await tester.tap(find.widgetWithText(FilledButton, l.ok));
      await tick(6);
    });
    expect(host.closed, 1);
    expect(manager.active.name, modern.name);
  });

  testWidgets("the overview of a modern skin sets it up in place", (
    tester,
  ) async {
    final registry = await tester.runAsync(() => SkinRegistry.load(temp));
    final manager = (await tester.runAsync(
      () => SkinManager.load(store: MemoryKeyValueStore()),
    ))!;
    addTearDown(manager.dispose);
    final host = _Host(
      manager,
      SkinPreviewer(registry!, SkinManager.defaultFormats),
    );
    tester.view
      ..physicalSize = const Size(900, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    expect(manager.active.modern, isTrue);
    await tester.runAsync(() async {
      Future<void> tick([int n = 3]) async {
        for (var i = 0; i < n; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            SkinsLocalizations.delegate,
          ],
          home: Scaffold(body: SkinsOverviewPage(host: host)),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tick(1);
        if (find.text(l10n.modernSettingsColorThemes).evaluate().isNotEmpty)
          break;
      }
      expect(find.text(l10n.modernSettings), findsWidgets);
      final apply = find.widgetWithText(FilledButton, l10n.applyAction);
      expect(tester.widget<FilledButton>(apply).onPressed, isNull);
      final options = find.byType(CheckboxListTile);
      if (options.evaluate().isNotEmpty) {
        await tester.tap(options.first);
        await tick();
        expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
        // The Apply button sits below the fold of the page's list: scroll
        // it into view, and let the scroll land, before tapping it.
        await tester.ensureVisible(apply);
        await tick(1);
        await tester.tap(apply);
        await tick(5);
      }
      // The scroll left the tab labels above the fold: bring the first one
      // back into view, and let the scroll land, before tapping it.
      final themes = find.text(l10n.modernSettingsColorThemes);
      await tester.ensureVisible(themes);
      await tick(1);
      await tester.tap(themes);
      await tick(5);
      expect(find.byType(ColorThemeTile), findsWidgets);
      final windows = find.text(l10n.modernSettingsWindows);
      if (windows.evaluate().isNotEmpty) {
        await tester.tap(windows);
        await tick(5);
        final switches = find.byType(SwitchListTile);
        if (switches.evaluate().isNotEmpty) {
          await tester.tap(switches.first);
          await tick();
          expect(host.open, isNotEmpty);
        }
      }
    });
  });
}
