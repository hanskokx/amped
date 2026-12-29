import "dart:typed_data";

import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/layer_art.dart";
import "package:amped_skin_studio/src/graphics/selection.dart";
import "package:flutter_test/flutter_test.dart";

const int _red = 0xFFFF0000;

/// A selection of 16 by 16 with [value] at (1, 1) and 255 at (0, 0).
PixelSelection _partly(int value) => PixelSelection.masked(
  4,
  4,
  Uint8List(16)
    ..[0] = 255
    ..[5] = value,
);

BitmapDocument _clear() => BitmapDocument.filled(4, 4, 0, isPng: true);

void main() {
  test("feathering softens the edge and keeps the middle", () {
    final soft = PixelSelection.rect(
      32,
      32,
      const PixelRect(8, 8, 16, 16),
    ).feathered(2)!;
    expect(soft.coverage(16, 16), 255);
    expect(soft.coverage(0, 0), 0);
    expect(soft.coverage(7, 16), inExclusiveRange(0, 128));
    expect(soft.coverage(8, 16), inExclusiveRange(127, 255));
    expect(soft.contains(8, 16), isTrue);
    expect(soft.contains(7, 16), isFalse);
    expect(soft.bounds!.left, lessThan(8));
  });

  test("the picture's edge does not fade a selection that reaches it", () {
    final all = PixelSelection.rect(8, 8, const PixelRect(0, 0, 8, 8));
    expect(all.feathered(3)!.coverage(0, 0), 255);
  });

  test("inverting, adding, taking away and intersecting weigh coverage", () {
    final half = _partly(100);
    expect(half.inverted!.coverage(1, 1), 155);
    final other = _partly(200);
    expect(half.combine(other)!.coverage(1, 1), 200);
    expect(other.combine(half, remove: true)!.coverage(1, 1), 155);
    expect(other.combine(half, intersect: true)!.coverage(1, 1), 100);
  });

  test("drawing inside a soft selection goes on as far as it covers", () {
    final doc = _clear()..clip = _partly(128);
    doc
      ..beginStep()
      ..stamp(1, 1, _red)
      ..stamp(1, 1, _red)
      ..stamp(2, 2, _red)
      ..stamp(0, 0, _red);
    expect(doc.layerPixel(0, 0), _red);
    expect(doc.layerPixel(1, 1), 0x80FF0000);
    expect(doc.layerPixel(2, 2), 0);
  });

  test("filling keeps to the selection", () {
    final doc = _clear()..clip = _partly(128);
    doc
      ..beginStep()
      ..fill(0, 0, _red);
    expect(doc.layerPixel(1, 1), 0x80FF0000);
    expect(doc.layerPixel(3, 3), 0);
  });

  test("copying and pasting keep how much was picked", () {
    final doc = BitmapDocument.filled(4, 4, _red, isPng: true);
    final picked = _partly(128);
    final patch = doc.copy(picked.bounds!, coverage: picked.coverage)!;
    final onto = _clear()..paste(patch, 0, 0);
    expect(onto.layerPixel(0, 0), _red);
    expect(onto.layerPixel(1, 1), 0x80FF0000);
    expect(onto.layerPixel(1, 0), 0);
  });

  test("erasing takes away as far as the selection covers", () {
    final doc = BitmapDocument.filled(4, 4, _red, isPng: true)
      ..beginStep()
      ..erase(_partly(128), 0);
    expect(doc.layerPixel(0, 0) >>> 24, 0);
    expect(doc.layerPixel(1, 1) >>> 24, 127);
    expect(doc.layerPixel(2, 2), _red);
  });

  test("a gradient within a soft selection is stored and drawn so", () {
    final art = GradientArt(
      from: Offset.zero,
      to: const Offset(4, 0),
      start: _red,
      end: _red,
      radial: false,
      within: _partly(128),
    );
    expect(art.render(4, 4)[5] >>> 24, 128);
    final json = art.toJson();
    final back = LayerArt.fromJson(json, 4, 4)! as GradientArt;
    expect(back.within!.coverage(1, 1), 128);
  });

  test("a gradient saved with a hard selection still loads", () {
    final art = GradientArt(
      from: Offset.zero,
      to: const Offset(4, 0),
      start: _red,
      end: _red,
      radial: false,
      within: _partly(255),
    );
    final json = art.toJson();
    expect(json.containsKey("within"), isTrue);
    final back = LayerArt.fromJson(json, 4, 4)! as GradientArt;
    expect(back.within!.coverage(1, 1), 255);
  });
}
