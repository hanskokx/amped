import "dart:io";
import "dart:typed_data";

import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:path_provider_platform_interface/path_provider_platform_interface.dart";
import "package:plugin_platform_interface/plugin_platform_interface.dart";

class _Fonts extends FontStore {
  final Map<String, Uint8List> files = {};

  @override
  Future<Map<String, Uint8List>> kept() async => Map.of(files);

  @override
  Future<void> keep(String name, Uint8List bytes) async => files[name] = bytes;

  @override
  Future<void> remove(String name) async => files.remove(name);
}

class _Support extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Support(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("the editor's own font is kept until another is chosen", () {
    final font = StudioSettings(MemoryKeyValueStore()).font;
    final style = font.style(size: 13, line: 20);
    expect(style.fontFamily, "packages/amped_theme/JetBrainsMono");
    expect(style.fontSize, 13);
    expect(style.height, 20 / 13);
    expect(style.fontFeatures, contains(const FontFeature.disable("liga")));
  });

  test("a chosen family stays itself under the app's own type", () {
    // The app's text names a font of a package, which must not stick to it.
    final style = AmpedText.base.merge(
      const EditorFont(family: "Menlo").style(size: 13, line: 20),
    );
    expect(style.fontFamily, "Menlo");
  });

  test("the font settings are kept and make the style", () async {
    final store = MemoryKeyValueStore();
    final settings = StudioSettings(store);
    await settings.setFont(
      const EditorFont(
        family: "Menlo",
        size: 16,
        lineHeight: 2,
        letterSpacing: 0.5,
        ligatures: true,
        features: "ss01, -zero cv02=3 nonsense",
      ),
    );
    final style = StudioSettings(store).font.style(size: 13, line: 20);
    expect(style.fontFamily, "Menlo");
    expect(style.fontSize, 16);
    expect(style.height, 2);
    expect(style.letterSpacing, 0.5);
    expect(style.fontFeatures, [
      const FontFeature.enable("liga"),
      const FontFeature.enable("calt"),
      const FontFeature("ss01"),
      const FontFeature("zero", 0),
      const FontFeature("cv02", 3),
    ]);
  });

  test("a loaded font file is kept, listed and removed", () async {
    final fonts = _Fonts();
    final settings = StudioSettings(MemoryKeyValueStore(), fonts: fonts);
    final bytes = File("fonts/Inter-Regular.ttf").readAsBytesSync();
    expect(await settings.addFontFile("Inter.ttf", bytes), "Inter");
    expect(settings.loadedFonts, {"Inter.ttf": "Inter"});
    expect(await settings.addFontFile("x.ttf", Uint8List(20)), isNull);
    expect(fonts.files.keys, ["Inter.ttf"]);
    await settings.removeFontFile("Inter.ttf");
    expect(settings.loadedFonts, isEmpty);
    expect(fonts.files, isEmpty);
  });

  test("installed fonts are found in the folders given", () async {
    final found = await scanFonts(["fonts", "no/such/folder"]);
    expect(
      [for (final face in found) (face.family, face.kind)],
      [
        ("Inter", FontKind.sansSerif),
        ("JetBrains Mono NL", FontKind.monospaced),
      ],
    );
  });

  test("the computer's own font folders are looked through", () async {
    await expectLater(scanFonts(), completes);
  });

  test("loaded font files live in the support folder", () async {
    final folder = Directory.systemTemp.createTempSync();
    addTearDown(() => folder.deleteSync(recursive: true));
    PathProviderPlatform.instance = _Support(folder.path);
    final store = SupportFontStore();
    expect(await store.kept(), isEmpty);
    final bytes = File("fonts/Inter-Regular.ttf").readAsBytesSync();
    await store.keep("Inter.ttf", bytes);
    expect((await store.kept()).keys, ["Inter.ttf"]);

    // What was kept is loaded again on the next start.
    final settings = StudioSettings(MemoryKeyValueStore(), fonts: store);
    for (var i = 0; i < 100 && settings.loadedFonts.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(settings.loadedFonts, {"Inter.ttf": "Inter"});

    await store.remove("Inter.ttf");
    expect(await store.kept(), isEmpty);
  });

  test("a copy changes only what it is given", () {
    const font = EditorFont(family: "Menlo", size: 16, lineHeight: 2);
    expect(font.copyWith(), font);
    expect(font.copyWith().hashCode, font.hashCode);
    final own = font.copyWith(
      family: () => null,
      size: () => null,
      lineHeight: () => null,
      letterSpacing: 1,
      ligatures: true,
      features: "zero",
    );
    expect(
      own,
      const EditorFont(letterSpacing: 1, ligatures: true, features: "zero"),
    );
  });

  test("a family's name is set in the family", () {
    const around = TextStyle(fontFamily: "Inter", fontSize: 14);
    expect(EditorFont.named(null, around), around);
    final named = EditorFont.named("Menlo", around);
    expect(named.fontFamily, "Menlo");
    expect(named.fontFamilyFallback, ["Inter"]);
    expect(named.fontSize, 14);
  });
}
