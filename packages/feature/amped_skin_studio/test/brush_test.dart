import "dart:typed_data";

import "package:amped_skin_studio/src/graphics/bitmap_document.dart";
import "package:flutter_test/flutter_test.dart";

const int _black = 0xFF000000;
const int _white = 0xFFFFFFFF;

int _red(int color) => (color >> 16) & 0xFF;

void main() {
  BitmapDocument sheet({bool isPng = false}) =>
      BitmapDocument.filled(16, 16, _black, isPng: isPng)..beginStep();

  test("a hard brush paints its whole shape in one color", () {
    final doc = sheet()..stamp(8, 8, _white, size: 5);
    expect(doc.pixel(8, 8), _white);
    expect(doc.pixel(6, 6), _white);
    expect(doc.pixel(5, 8), _black);
  });

  test("a soft brush fades from its middle to its edge", () {
    final doc = sheet()..stamp(8, 8, _white, size: 7, hardness: 0);
    final across = [for (var x = 8; x < 12; x++) _red(doc.pixel(x, 8))];
    expect(across.first, 255);
    for (var i = 1; i < across.length; i++) {
      expect(across[i], lessThan(across[i - 1]));
    }
    expect(across.last, inExclusiveRange(0, 128));
    expect(doc.pixel(12, 8), _black);
  });

  test("a brush of one pixel stays hard", () {
    final doc = sheet()..stamp(8, 8, _white, hardness: 0);
    expect(doc.pixel(8, 8), _white);
  });

  test("dabs of one step do not build up, and a new step does", () {
    final doc = sheet()..stamp(8, 8, _white, size: 4, hardness: 0);
    final once = doc.pixel(8, 8);
    doc
      ..stamp(8, 8, _white, size: 4, hardness: 0)
      ..line(8, 8, 8, 8, _white, size: 4, hardness: 0);
    expect(doc.pixel(8, 8), once);
    doc
      ..beginStep()
      ..stamp(8, 8, _white, size: 4, hardness: 0);
    expect(_red(doc.pixel(8, 8)), greaterThan(_red(once)));
    doc.undo();
    expect(doc.pixel(8, 8), once);
  });

  test("soft edges are kept in a saved bitmap", () {
    final doc = sheet()..stamp(8, 8, _white, size: 7, hardness: 0);
    final saved = BitmapDocument.decode("a.bmp", doc.encode())!;
    for (var x = 5; x < 12; x++) {
      expect(saved.pixel(x, 8), doc.pixel(x, 8));
    }
    expect(_red(saved.pixel(11, 8)), inExclusiveRange(0, 255));
  });

  test("a soft eraser leaves a png partly transparent, without a tint", () {
    final doc = BitmapDocument.filled(16, 16, 0xFF336699, isPng: true)
      ..beginStep()
      ..stamp(8, 8, 0, size: 7, hardness: 0);
    final edge = doc.pixel(11, 8);
    expect(edge >>> 24, inExclusiveRange(0, 255));
    expect(edge & 0x00FFFFFF, 0x336699);
    expect(doc.pixel(8, 8) >>> 24, 0);
    final Uint8List bytes = doc.encode();
    expect(BitmapDocument.decode("a.png", bytes)!.pixel(11, 8), edge);
  });
}
