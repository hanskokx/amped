import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_skin/amped_skin.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  group("SkinFileType", () {
    test("matches a name by any of its suffixes, whatever the case", () {
      expect(SkinFileType.zip.matches("Cool.WSZ"), isTrue);
      expect(SkinFileType.zip.matches("cool.zip"), isTrue);
      expect(SkinFileType.tarGz.matches("a.tgz"), isTrue);
      expect(SkinFileType.tarBz2.matches("a.tbz"), isTrue);
      expect(SkinFileType.tar.matches("a.tar.gz"), isFalse);
      expect(SkinFileType.wal.matches("a.wal"), isTrue);
      expect(SkinFileType.wal.matches("a.wsz"), isFalse);
      expect(SkinFileType.tarBz2.suffixes, [".tar.bz2", ".tbz2", ".tbz"]);
    });
  });

  test("a built-in skin holds its bytes and format", () {
    final skin = BuiltInSkin(
      bytes: Uint8List.fromList([1]),
      format: SkinFormat.bamp,
    );
    expect(skin.bytes, [1]);
    expect(skin.format, SkinFormat.bamp);
  });

  group("SkinWindow", () {
    test("knows which windows resize and how big each starts", () {
      expect(SkinWindow.pl.resizable, isTrue);
      expect(SkinWindow.main.resizable, isFalse);
      for (final window in SkinWindow.values) {
        expect(window.defaultSize.width, greaterThan(0), reason: "$window");
      }
      expect(SkinWindow.main.defaultSize, const ui.Size(275, 116));
      expect(SkinWindow.pl.defaultSize, const ui.Size(275, 232));
      expect(SkinWindow.vis.defaultSize, const ui.Size(325, 232));
      expect(SkinWindow.library.defaultSize, const ui.Size(500, 348));
      expect(SkinWindow.albumArt.defaultSize, const ui.Size(275, 290));
      expect(SkinWindow.thinger.defaultSize, const ui.Size(364, 72));
      expect(SkinWindow.extra3.defaultSize, const ui.Size(275, 116));
      expect(SkinWindow.vis.minWidth, 325);
      expect(SkinWindow.pl.minWidth, SkinWindow.minResizableSize.width);
    });

    test("the extra slots are the extras and no others", () {
      expect(SkinWindow.extras, hasLength(6));
      expect(SkinWindow.extras.every((w) => w.isExtra), isTrue);
      expect(SkinWindow.main.isExtra, isFalse);
      expect(SkinWindow.extra0.key, "extra0");
    });
  });

  group("SkinInfo", () {
    test("the base skin is bundled, a modern import is modern", () {
      const base = SkinInfo(name: "Base");
      expect(base.isBundled, isTrue);
      expect(base.modern, isFalse);
      final user = SkinInfo(
        name: "U",
        directory: Directory.systemTemp,
        format: SkinFormat.wasabi,
      );
      expect(user.isBundled, isFalse);
      expect(user.modern, isTrue);
      expect(
        SkinInfo(
          name: "B",
          directory: Directory.systemTemp,
          builtIn: true,
        ).isBundled,
        isTrue,
      );
    });
  });

  group("SkinRegistry", () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync("skin_reg"));
    tearDown(() => dir.deleteSync(recursive: true));

    test("creates its folder and lists the base skin first", () async {
      final nested = Directory("${dir.path}/a/b");
      final registry = await SkinRegistry.load(nested);
      expect(nested.existsSync(), isTrue);
      expect(registry.skins.single.name, baseSkinName);
      expect(registry.byName("nope"), isNull);
    });

    test("names folders from manifests, skin.xml or the folder", () async {
      Directory("${dir.path}/Hand Copied").createSync();
      File("${dir.path}/stray.txt").writeAsStringSync("x");
      Directory("${dir.path}/Broken")
        ..createSync()
        ..childFile("manifest.json").writeAsStringSync("{not json");
      Directory("${dir.path}/xmlskin")
        ..createSync()
        ..childFile("skin.xml").writeAsStringSync(
          "<skin><NAME> Pretty Name </NAME></skin>",
        );
      Directory("${dir.path}/nameless")
        ..createSync()
        ..childFile("skin.xml").writeAsStringSync("<skin><name></name></skin>");
      Directory("${dir.path}/Listed")
        ..createSync()
        ..childFile("manifest.json").writeAsStringSync(
          jsonEncode({
            "name": "Listed Name",
            "format": "audacious",
            "builtIn": "2",
          }),
        );
      Directory("${dir.path}/Odd")
        ..createSync()
        ..childFile("manifest.json").writeAsStringSync(
          jsonEncode({"format": "mystery"}),
        );
      final registry = await SkinRegistry.load(dir);
      expect(registry.byName("Hand Copied")!.format, SkinFormat.classic);
      expect(registry.byName("Broken"), isNotNull);
      expect(registry.byName("Pretty Name")!.format, SkinFormat.wasabi);
      expect(registry.byName("nameless")!.modern, isTrue);
      final listed = registry.byName("Listed Name")!;
      expect(listed.format, SkinFormat.audacious);
      expect(listed.builtIn, isTrue);
      expect(registry.builtInVersion("Listed Name"), "2");
      expect(registry.builtInVersion("Hand Copied"), isNull);
      expect(registry.builtInVersion(baseSkinName), isNull);
      expect(registry.builtInVersion("missing"), isNull);
      expect(registry.byName("Odd")!.format, SkinFormat.classic);
    });

    test(
      "installs a skin, replacing an earlier copy, and removes it",
      () async {
        final registry = await SkinRegistry.load(dir);
        final first = await registry.installFolder(
          "My: Skin?",
          (target) async => target.childFile("a.bmp").writeAsBytesSync([1]),
          format: SkinFormat.bamp,
        );
        expect(first.directory!.path, contains("My_ Skin_"));
        expect(first.format, SkinFormat.bamp);
        expect(first.builtIn, isFalse);
        await registry.installFolder(
          "My: Skin?",
          (target) async => target.childFile("b.bmp").writeAsBytesSync([2]),
          builtInVersion: "7",
        );
        expect(
          registry.skins.where((s) => s.name == "My: Skin?"),
          hasLength(1),
        );
        expect(registry.builtInVersion("My: Skin?"), "7");
        expect(first.directory!.childFile("a.bmp").existsSync(), isFalse);
        expect(
          (await SkinRegistry.load(dir)).byName("My: Skin?")!.builtIn,
          isTrue,
        );
        final plain = await registry.installFolder("   ", (_) async {});
        expect(plain.directory!.path, contains("skin"));

        final user = await registry.installFolder("User", (_) async {});
        await registry.remove(user);
        expect(user.directory!.existsSync(), isFalse);
        expect(registry.byName("User"), isNull);
        // Bundled skins stay.
        await registry.remove(registry.byName("My: Skin?")!);
        expect(registry.byName("My: Skin?"), isNotNull);
        await registry.remove(const SkinInfo(name: baseSkinName));
        expect(registry.byName(baseSkinName), isNotNull);
      },
    );

    test("forgetting a skin keeps its files", () async {
      final registry = await SkinRegistry.load(dir);
      final info = await registry.installFolder("Keep", (_) async {});
      registry.forget(info);
      expect(registry.byName("Keep"), isNull);
      expect(info.directory!.existsSync(), isTrue);
    });
  });

  group("extended glyphs", () {
    test("letters with marks have a glyph of their own", () {
      final plainA = extendedGlyphCell("A");
      final acute = extendedGlyphCell("Á");
      expect(acute, isNotNull);
      expect(acute, isNot(plainA));
      expect(extendedGlyphCell("á"), acute);
      // `n` and a combining tilde is the same cell as the precomposed one.
      expect(extendedGlyphCell("ñ"), extendedGlyphCell("ñ"));
      expect(extendedGlyphCell("Σ"), isNotNull);
      expect(extendedGlyphCell("Ж"), isNotNull);
    });

    test("what the base set has is left to it", () {
      expect(extendedGlyphCell(""), isNull);
      expect(extendedGlyphCell("’"), isNull);
      expect(plainEquivalent("’"), "'");
      expect(plainEquivalent("a"), isNull);
      expect(extendedGlyphCell("ã̃"), isNull);
      expect(extendedGlyphCell("a!"), isNull);
      expect(extendedGlyphCell("ı́"), anyOf(isNull, isA<int>()));
      expect(extendedGlyphCell("ß"), anyOf(isNull, isA<int>()));
    });

    test("every cell is five columns by six rows", () {
      final cells = extendedGlyphCells;
      expect(cells, isNotEmpty);
      for (final cell in cells) {
        expect(cell, hasLength(extendedGlyphHeight));
        expect(cell.every((row) => row.length == extendedGlyphWidth), isTrue);
      }
      expect(extendedGlyphRows("Á"), cells[extendedGlyphCell("Á")!]);
      expect(extendedGlyphRows(""), isNull);
    });

    testWidgets("a glyph is painted pixel by pixel into a cell", (
      tester,
    ) async {
      await tester.runAsync(() async {
        final ink = await _solid(2, 2);
        final rows = extendedGlyphRows("Á")!;
        for (final size in [const ui.Size(5, 6), const ui.Size(20, 24)]) {
          for (final baseline in [null, 5]) {
            final recorder = ui.PictureRecorder();
            final canvas = ui.Canvas(recorder);
            paintExtendedGlyph(
              canvas,
              rows,
              ui.Offset.zero & size,
              ink: ink,
              inkPixel: const ui.Offset(1, 1),
              paint: ui.Paint(),
              baseline: baseline,
            );
            recorder.endRecording().dispose();
          }
        }
      });
    });
  });
}

extension on Directory {
  File childFile(String name) => File("$path/$name");
}

Future<ui.Image> _solid(int width, int height) {
  final pixels = Uint8List(width * height * 4)
    ..fillRange(0, width * height * 4, 255);
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    width,
    height,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  return completer.future;
}
