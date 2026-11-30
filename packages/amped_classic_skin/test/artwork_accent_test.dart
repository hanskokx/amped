import "dart:typed_data";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter_test/flutter_test.dart";

/// A [width]×[height] bitmap of the 0xRRGGBB color [at] gives each pixel.
BmpImage _bitmap(int width, int height, int Function(int x, int y) at) {
  final rgba = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final color = at(x, y);
      rgba.setAll((y * width + x) * 4, [
        color >> 16,
        (color >> 8) & 0xff,
        color & 0xff,
        255,
      ]);
    }
  }
  return BmpImage(width: width, height: height, rgba: rgba);
}

void main() {
  test("filler outside the shown sprites is left out", () {
    // A playlist sheet whose first top corner is orange; everything below the
    // sprites' rows is cyan filler.
    final accent = classicSkinAccent({
      "pledit.bmp": _bitmap(
        280,
        186,
        (x, y) => y >= 110
            ? 0x00c6ff
            : x < 25 && y < 20
            ? 0xe08020
            : 0x606060,
      ),
    })!;
    expect(accent.r, greaterThan(accent.b));
  });

  test("a sheet smaller than the classic one is read as far as it goes", () {
    final accent = classicSkinAccent({
      "main.bmp": _bitmap(100, 50, (x, y) => 0x2050c0),
    })!;
    expect(accent.b, greaterThan(accent.r));
  });

  test("artwork of grays has no accent", () {
    expect(
      classicSkinAccent({"main.bmp": _bitmap(275, 116, (x, y) => 0x808080)}),
      isNull,
    );
  });
}
