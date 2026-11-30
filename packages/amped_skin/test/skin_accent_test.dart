import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_skin/amped_skin.dart";
import "package:flutter_test/flutter_test.dart";

/// Opaque RGBA pixels: `count` of each 0xRRGGBB color.
Uint8List _pixels(Map<int, int> colors) => Uint8List.fromList([
  for (final MapEntry(key: color, value: count) in colors.entries)
    for (var i = 0; i < count; i++) ...[
      color >> 16,
      (color >> 8) & 0xff,
      color & 0xff,
      255,
    ],
]);

ui.Color? _accent(Map<int, int> colors) =>
    skinAccentOf(skinAccentSamples(_pixels(colors)));

void main() {
  test("no pixels and grays have no accent", () {
    expect(_accent({}), isNull);
    expect(_accent({0x000000: 100, 0x808080: 100}), isNull);
  });

  test("see-through pixels are left out", () {
    final pixels = Uint8List.fromList([50, 100, 200, 100]);
    expect(skinAccentSamples(pixels), isEmpty);
  });

  test("the accent of one color is that color", () {
    final accent = _accent({0x3264c8: 100})!;
    expect(accent.r * 255, closeTo(0x32, 2));
    expect(accent.g * 255, closeTo(0x64, 2));
    expect(accent.b * 255, closeTo(0xc8, 2));
  });

  test("shades of one hue outweigh a flat patch of another", () {
    // Each blue alone weighs less than the red; together they weigh more.
    final accent = _accent({
      0xed1c24: 100,
      0x1a3974: 150,
      0x3c5991: 150,
      0x5a77b0: 150,
    })!;
    expect(accent.b, greaterThan(accent.r));
  });

  test("blacks, whites and grays have no hue", () {
    for (final color in [0xff000000, 0xffffffff, 0xff6b6b6f]) {
      expect(skinColorHasHue(ui.Color(color)), isFalse);
    }
    expect(skinColorHasHue(const ui.Color(0xff0000c6)), isTrue);
  });
}
