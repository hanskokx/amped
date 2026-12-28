import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/pixel_transform.dart";
import "package:amped_skin_studio/src/graphics/selection.dart";
import "package:flutter_test/flutter_test.dart";

const int _black = 0xFF000000;
const int _red = 0xFFFF0000;
const int _white = 0xFFFFFFFF;

/// White, with a red layer over all of it.
BitmapDocument _doc() => BitmapDocument.filled(8, 8, _white, isPng: true)
  ..addLayer("a")
  ..fill(0, 0, _red);

PixelSelection _left() =>
    PixelSelection.rect(8, 8, const PixelRect(0, 0, 4, 8));

BitmapDocument _again(BitmapDocument doc) {
  final bytes = SkinStudioFile(
    SkinProject.blank(SkinKind.classic, "Sample"),
    layers: {"a.png": doc.saveLayers()},
  ).encode();
  final again = BitmapDocument.filled(8, 8, _white, isPng: true);
  expect(
    again.loadLayers(SkinStudioFile.decode(bytes)!.layers["a.png"]!),
    isTrue,
  );
  return again;
}

void main() {
  test("a mask reveals or hides all, or what is selected", () {
    for (final (hide, from, left, right) in [
      (false, null, _red, _red),
      (true, null, _white, _white),
      (false, _left(), _red, _white),
      (true, _left(), _white, _red),
    ]) {
      final doc = _doc()..addMask(from: from, hide: hide);
      expect(
        (doc.pixel(1, 1), doc.pixel(6, 6)),
        (left, right),
        reason: "hide $hide, from $from",
      );
      expect(doc.editingMask, isTrue);
    }
  });

  test("a mask is turned off, thinned and feathered without changing it", () {
    final doc = _doc()..addMask(from: _left());
    final kept = Uint32List.fromList(doc.layers[1].mask!.pixels);

    doc.setMask(enabled: false);
    expect(doc.pixel(6, 6), _red);
    doc.setMask(enabled: true, density: 0.5);
    expect(doc.pixel(6, 6), 0xFFFF8080);
    doc.setMask(density: 1, feather: 2);
    expect(doc.pixel(4, 4), isNot(anyOf(_red, _white)));
    expect(doc.layers[1].mask!.pixels, kept);
    doc.undo();
    expect(doc.layers[1].mask!.feather, 0);
  });

  test("a mask is made from what is transparent", () {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addLayer("a")
      ..setPixel(1, 1, 0x80FF0000)
      ..addMaskFromTransparency();
    expect(doc.layers[1].mask!.pixels[9] & 0xFF, 0x80);
    expect(doc.layers[1].pixels[9] >>> 24, 0xFF);
    expect(doc.layers[1].mask!.pixels[0] & 0xFF, 0);
  });

  test("a mask is taken as a selection", () {
    final doc = _doc()..addMask(from: _left());
    final picked = doc.maskSelection()!;
    expect(picked.bounds, const PixelRect(0, 0, 4, 8));
  });

  test("a mask is inverted", () {
    final doc = _doc()
      ..addMask(from: _left())
      ..invertMask();
    expect((doc.pixel(1, 1), doc.pixel(6, 6)), (_white, _red));
  });

  test("a mask moves or is copied to another layer", () {
    final doc = _doc()
      ..addMask(from: _left())
      ..addLayer("b")
      ..moveMask(1, 2, copy: true);
    expect(doc.layers[1].mask, isNotNull);
    expect(doc.layers[2].mask, isNotNull);
    doc
      ..removeMask()
      ..moveMask(1, 2);
    expect(doc.layers[1].mask, isNull);
    expect(doc.layers[2].mask, isNotNull);
  });

  test("a group has a mask of its own, painted on like any other", () {
    final doc = _doc()
      ..addLayer("b")
      ..groupLayers([1, 2], "G");
    final id = doc.layers[1].group!.id;
    doc.addMask(group: id, from: _left());
    expect((doc.pixel(1, 1), doc.pixel(6, 6)), (_red, _white));
    expect(doc.editingMask, isTrue);
    expect(doc.layers[1].mask, isNull);
    doc
      ..beginStep()
      ..setPixel(1, 1, _black);
    expect(doc.pixel(1, 1), _white);
    doc.undo();
    expect(doc.pixel(1, 1), _red);
    final again = _again(doc);
    expect(again.pixel(6, 6), _white);
    expect(again.layers[1].group!.mask, isNotNull);
    doc.removeMask(group: id);
    expect(doc.pixel(6, 6), _red);
  });

  test("a clipped layer shows only where the one under it does", () {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addLayer("base")
      ..fill(0, 0, _black)
      ..addMask(from: _left())
      ..addLayer("top")
      ..fill(0, 0, _red)
      ..setClipped(2, clipped: true);
    expect((doc.pixel(1, 1), doc.pixel(6, 6)), (_red, _white));
    doc.showLayer(1, visible: false);
    expect(doc.pixel(1, 1), _white);
    doc.showLayer(1, visible: true);
    expect(_again(doc).pixel(6, 6), _white);
  });

  test("mask settings and clipping come back from a project file", () {
    final doc = _doc()
      ..addMask(from: _left())
      ..setMask(enabled: false, linked: false, density: 0.25, feather: 3);
    final mask = _again(doc).layers[1].mask!;
    expect(
      (mask.enabled, mask.linked, mask.density, mask.feather),
      (false, false, 0.25, 3.0),
    );
  });

  test("a linked mask is transformed with its layer, an unlinked one not", () {
    for (final linked in [true, false]) {
      final doc = _doc()
        ..addMask(from: _left())
        ..setMask(linked: linked)
        ..editingMask = false;
      final moving = PixelTransform.of(
        doc,
        PixelSelection.rect(8, 8, const PixelRect(0, 0, 8, 8)),
        erased: 0,
      )!;
      moving.apply(moving.frame.moved(const Offset(2, 0)));
      final mask = doc.layers[1].mask!.pixels;
      expect(mask[5], linked ? _white : _black, reason: "linked $linked");
      expect(doc.editingMask, isFalse);
      doc.undo();
      expect(doc.layers[1].mask!.pixels[5], _black);
    }
  });
}
