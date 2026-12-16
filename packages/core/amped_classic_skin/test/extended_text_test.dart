import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter_test/flutter_test.dart";

/// A `text.bmp` with [paper] all over and a pixel of [ink] on each of the
/// six rows in the first cell of the first two rows of glyphs.
Uint8List _textBitmap(int paper, List<int> ink) {
  const width = 155;
  const height = 18;
  final rgba = Uint8List(width * height * 4);
  void put(int x, int y, int rgb) {
    final i = (y * width + x) * 4;
    rgba[i] = (rgb >> 16) & 0xFF;
    rgba[i + 1] = (rgb >> 8) & 0xFF;
    rgba[i + 2] = rgb & 0xFF;
    rgba[i + 3] = 0xFF;
  }

  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      put(x, y, paper);
    }
  }
  for (var y = 0; y < 6; y++) {
    put(1, y, ink[y]);
    put(1, 6 + y, ink[y]);
  }
  return rgba;
}

ui.Image _blankText() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    const ui.Rect.fromLTWH(0, 0, 155, 18),
    ui.Paint()..color = const ui.Color(0xFF000000),
  );
  return recorder.endRecording().toImageSync(155, 18);
}

void main() {
  runicTickerTest();
  group("the glyph table", () {
    test("every glyph is six rows of five", () {
      for (final cell in extendedGlyphCells) {
        expect(cell, hasLength(extendedGlyphHeight));
        for (final row in cell) {
          expect(row, hasLength(extendedGlyphWidth));
        }
      }
    });

    test("covers what skins' own text lacks", () {
      for (final char in "ñÑáéíóúüÿçßøæœåäö¿¡«»€£ŁłŒžčřąęΩΣλдЖщЁй;|".runes) {
        final c = String.fromCharCode(char);
        expect(extendedGlyphCell(c), isNotNull, reason: c);
      }
    });

    test("a lowercase letter is its capital", () {
      expect(extendedGlyphCell("ñ"), extendedGlyphCell("Ñ"));
      expect(extendedGlyphCell("д"), extendedGlyphCell("Д"));
      expect(extendedGlyphCell("ς"), extendedGlyphCell("Σ"));
    });

    test("n and a combining tilde is ñ", () {
      expect(extendedGlyphCell("ñ"), extendedGlyphCell("ñ"));
      expect(extendedGlyphCell("é"), extendedGlyphCell("é"));
    });

    test("a letter with a mark differs from the plain one", () {
      expect(extendedGlyphCell("Ö"), isNot(extendedGlyphCell("Ó")));
      expect(extendedGlyphCell("Ñ"), isNot(extendedGlyphCell("Ö")));
    });

    test("leaves out what it has no glyph for", () {
      for (final char in ["日", "ا", "א", "ก", "😀", "5", " "]) {
        expect(extendedGlyphCell(char), isNull, reason: char);
      }
    });

    test("typographic punctuation is the skin's own", () {
      expect(plainEquivalent("—"), "-");
      expect(plainEquivalent("’"), "'");
      expect(plainEquivalent("“"), '"');
      expect(extendedGlyphCell("—"), isNull);
    });
  });

  group("TextPalette", () {
    test("reads paper and ink off text.bmp, row by row", () {
      const ink = [0xFF0000, 0xEE0000, 0xDD0000, 0xCC0000, 0xBB0000, 0xAA0000];
      final palette = TextPalette.fromBitmap(
        _textBitmap(0x101010, ink),
        155,
        18,
      );
      for (var y = 0; y < 6; y++) {
        expect(palette.paperAt(y), const ui.Color(0xFF101010));
        expect(palette.inkAt(y), ui.Color(0xFF000000 | ink[y]));
      }
    });

    test("falls back to classic green on a bitmap too small to read", () {
      final palette = TextPalette.fromBitmap(Uint8List(16), 2, 2);
      expect(palette.inkAt(0), TextPalette.classic.inkAt(0));
    });
  });

  testWidgets("extended glyphs are drawn in the skin's colors", (tester) async {
    await tester.runAsync(() async {
      const palette = TextPalette(
        ink: [ui.Color(0xFFFF8800)],
        paper: [ui.Color(0xFF001122)],
      );
      final font = TextFont(_blankText(), palette: palette);
      final recorder = ui.PictureRecorder();
      font.paintGlyph(
        ui.Canvas(recorder),
        "ñ",
        const ui.Rect.fromLTWH(0, 0, 5, 6),
        ui.Paint()..filterQuality = ui.FilterQuality.none,
      );
      final image = recorder.endRecording().toImageSync(5, 6);
      final data = (await image.toByteData())!.buffer.asUint8List();
      final colors = <int>{
        for (var i = 0; i < data.length; i += 4)
          (data[i] << 16) | (data[i + 1] << 8) | data[i + 2],
      };
      expect(colors, {0xFF8800, 0x001122});
    });
  });
}

void runicTickerTest() {
  group("script no sheet covers", () {
    test("draws in the system font, wide ones two cells", () {
      expect(TextFont.usesSystemFont("ᚱ"), isTrue);
      expect(TextFont.usesSystemFont("A"), isFalse);
      expect(TextFont.usesSystemFont(" "), isFalse);
      expect(TextFont.usesSystemFont("ñ"), isFalse);
      expect(TextFont.cellsOf("ᚱ"), 1);
      expect(TextFont.cellsOf("日"), 2);
    });
  });
}
