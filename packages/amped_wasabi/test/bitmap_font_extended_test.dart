import "dart:ui" as ui;

import "package:amped_skin/amped_skin.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

const _ink = ui.Color(0xFF33CCFF);

/// A 20×10 font picture of one lit pixel, at (3, 2), on nothing.
ui.Image _picture() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    const ui.Rect.fromLTWH(3, 2, 1, 1),
    ui.Paint()..color = _ink,
  );
  return recorder.endRecording().toImageSync(20, 10);
}

WasabiBitmapFont _font({ui.Offset? ink = const ui.Offset(3, 2)}) {
  final image = _picture();
  return WasabiBitmapFont(
    table: WasabiBitmap(image, const ui.Rect.fromLTWH(0, 0, 20, 10)),
    charWidth: 10,
    charHeight: 22,
    hSpacing: -1,
    vSpacing: 0,
    inkPixel: ink,
  );
}

/// [cell]'s pixels after [rows] are painted into it, as 0xRRGGBB or null for
/// none, row by row.
Future<List<List<int?>>> _paint(
  List<String> rows,
  ui.Size cell,
  ui.Image picture,
) async {
  final recorder = ui.PictureRecorder();
  paintExtendedGlyph(
    ui.Canvas(recorder),
    rows,
    ui.Offset.zero & cell,
    ink: picture,
    inkPixel: const ui.Offset(3, 2),
    paint: ui.Paint()..filterQuality = ui.FilterQuality.none,
  );
  final image = recorder.endRecording().toImageSync(
    cell.width.toInt(),
    cell.height.toInt(),
  );
  final data = (await image.toByteData())!;
  return [
    for (var y = 0; y < image.height; y++)
      [
        for (var x = 0; x < image.width; x++)
          data.getUint8((y * image.width + x) * 4 + 3) == 0
              ? null
              : (data.getUint8((y * image.width + x) * 4) << 16) |
                    (data.getUint8((y * image.width + x) * 4 + 1) << 8) |
                    data.getUint8((y * image.width + x) * 4 + 2),
      ],
  ];
}

void main() {
  test("what the table has no cell for comes from the built-in glyphs", () {
    final font = _font();
    expect(font.extendedGlyph("ñ"), isNotNull);
    expect(font.extendedGlyph("Ж"), isNotNull);
    expect(font.extendedGlyph("ñ"), extendedGlyphRows("ñ"));
    // ASCII, and what the built-in set lacks, stay the table's.
    expect(font.extendedGlyph("A"), isNull);
    expect(font.extendedGlyph("日"), isNull);
  });

  test("a table with no color to give leaves them out", () {
    expect(_font(ink: null).extendedGlyph("ñ"), isNull);
  });

  test("a character is one place, however it is spelled", () {
    final font = _font();
    expect(font.textWidth("ñ"), font.advance);
    expect(font.textWidth("ñ"), font.advance);
    expect(font.textWidth("LLAMA"), 5 * font.advance);
  });

  testWidgets("a glyph is painted in the color of the table's pixel", (
    tester,
  ) async {
    await tester.runAsync(() async {
      final pixels = await _paint(
        extendedGlyphRows("ñ")!,
        const ui.Size(10, 22),
        _picture(),
      );
      final colors = {
        for (final row in pixels)
          for (final p in row)
            if (p != null) p,
      };
      expect(colors, {0x33CCFF});
      // At 2× it is dots a pixel smaller than their place, in the middle.
      expect(pixels.first.every((p) => p == null), isTrue);
      expect(pixels.last.every((p) => p == null), isTrue);
      expect(pixels.expand((r) => r).whereType<int>().length, lessThan(30));
    });
  });

  testWidgets("a cell too small for a pixel each still shows the glyph", (
    tester,
  ) async {
    await tester.runAsync(() async {
      final pixels = await _paint(
        extendedGlyphRows("ñ")!,
        const ui.Size(4, 8),
        _picture(),
      );
      expect(pixels.expand((r) => r).whereType<int>(), isNotEmpty);
    });
  });

  group("the system font for the rest", () {
    test("is for what neither the table nor the built-in glyphs have", () {
      final font = _font();
      for (final char in ["日", "한", "ا", "א", "ก", "म"]) {
        expect(font.usesSystemFont(char), isTrue, reason: char);
      }
      for (final char in ["A", "ñ", "Ж", "é", " ", "\u200B", "\u00A0", "5"]) {
        expect(font.usesSystemFont(char), isFalse, reason: char);
      }
    });

    test("has no color to draw in when the table gives none", () {
      expect(_font(ink: null).usesSystemFont("日"), isFalse);
    });

    test("a wide character takes two cells, any other one", () {
      final font = _font();
      expect(font.cellsOf("日"), 2);
      expect(font.cellsOf("한"), 2);
      expect(font.cellsOf("ا"), 1);
      expect(font.cellsOf("A"), 1);
      expect(font.textWidth("日本"), 4 * font.advance);
      expect(font.textWidth("a日b"), 4 * font.advance);
    });
  });

  group("right-to-left text", () {
    test("a run of it is one segment, with what is between its words", () {
      final font = _font();
      final segments = font.segments("سلام - دنیا");
      expect(segments, hasLength(1));
      expect(segments.single.rtl, isTrue);
      expect(segments.single.text, "سلام - دنیا");
      expect(segments.single.cells, greaterThan(0));
    });

    test("left-to-right text around it stays apart", () {
      final font = _font();
      final segments = font.segments("abc سلام 123");
      expect(
        [for (final s in segments) (s.text, s.rtl)],
        [
          ("abc ", false),
          ("سلام", true),
          (" 123", false),
        ],
      );
    });

    test("the first character with a direction sets the text's", () {
      final font = _font();
      expect(font.isRtl("سلام abc"), isTrue);
      expect(font.isRtl("123 سلام"), isTrue);
      expect(font.isRtl("abc سلام"), isFalse);
      expect(font.isRtl("日本語"), isFalse);
      expect(font.isRtl(""), isFalse);
    });

    test("Hebrew is a run too", () {
      expect(_font().segments("שלום").single.rtl, isTrue);
    });

    test("with no color to draw in it is no run", () {
      final segments = _font(ink: null).segments("سلام");
      expect(segments.every((s) => !s.rtl), isTrue);
    });

    test("its width is its cells, and the rest are one cell each", () {
      final font = _font();
      final run = font.segments("سلام").single;
      expect(font.textWidth("سلام"), run.cells * font.advance);
      expect(
        font.textWidth("ab سلام"),
        3 * font.advance + run.cells * font.advance,
      );
    });
  });
}
