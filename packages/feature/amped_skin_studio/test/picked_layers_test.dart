import "dart:typed_data";

import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";

BitmapDocument _doc(List<String> names) {
  final doc = BitmapDocument.filled(4, 4, 0, isPng: true);
  doc.renameLayer(0, names.first);
  for (final name in names.skip(1)) {
    doc.addLayer(name);
  }
  return doc;
}

List<String> _names(BitmapDocument doc) => [
  for (final layer in doc.layers) layer.name,
];

List<bool> _clipped(BitmapDocument doc) => [
  for (final layer in doc.layers) layer.clipped,
];

void main() {
  test("an added layer is the one commands act on, not those picked", () {
    for (final add in <void Function(BitmapDocument)>[
      (doc) => doc.addLayer("new"),
      (doc) => doc.duplicateLayer("new"),
      (doc) => doc.pasteAsLayer(
        PixelPatch(1, 1, Uint32List.fromList([0xFFFF0000])),
        0,
        0,
        "new",
      ),
      (doc) => doc.insertLayers(_doc(["new"]).copyLayers([0], (l) => l.name)),
    ]) {
      final doc = _doc(["a", "b", "c"]);
      doc.picks.picked.addAll([doc.layers[0].pixels, doc.layers[1].pixels]);
      doc.picks.group = 1;
      add(doc);
      expect(doc.picks.chosen(doc), [doc.active]);
      expect(doc.picks.group, isNull);
      doc.removeLayers(doc.picks.chosen(doc));
      expect(_names(doc), ["a", "b", "c"]);
    }
  });

  test("undo and redo keep the layers picked", () {
    final doc = _doc(["a", "b", "c", "d"]);
    doc.picks.picked.addAll([doc.layers[1].pixels, doc.layers[3].pixels]);
    doc
      ..beginStep()
      ..setPixel(0, 0, 0xFFFF0000)
      ..undo();
    expect(doc.picks.chosen(doc), [1, 3]);
    doc.redo();
    expect(doc.picks.chosen(doc), [1, 3]);
  });

  test(
    "Move down past a clipping group leaves no clipping on the wrong base",
    () {
      final doc = _doc(["x", "base", "top"])
        ..setClipped(2, clipped: true)
        ..moveLayerTo(1, 0);
      expect(_names(doc), ["base", "x", "top"]);
      expect(_clipped(doc), [false, false, false]);
    },
  );

  test("a clipped layer moved to the bottom is let go", () {
    final doc = _doc(["base", "top"])
      ..setClipped(1, clipped: true)
      ..moveLayerTo(1, 0);
    expect(_clipped(doc), [false, false]);
  });

  test("a copy of a base goes above what is clipped to it", () {
    final doc = _doc(["base", "top", "other"])..setClipped(1, clipped: true);
    doc.duplicateLayers([0, 2], (l) => "${l.name}+");
    expect(_names(doc), ["base", "top", "base+", "other", "other+"]);
    expect(_clipped(doc), [false, true, false, false, false]);
  });

  test("a base dropped beside another layer does not become clipped", () {
    final doc = _doc(["base", "top", "under", "held"])
      ..setClipped(1, clipped: true)
      ..setClipped(3, clipped: true);
    doc.placeLayers([0, 1], at: 3, into: const []);
    expect(_names(doc), ["under", "base", "top", "held"]);
    expect(_clipped(doc), [false, false, true, false]);
  });

  test("duplicating several layers makes the top copy active", () {
    final doc = _doc(["a", "b", "c"])..duplicateLayers([0, 2], (l) => "+");
    expect(_names(doc), ["a", "+", "b", "c", "+"]);
    expect(doc.active, 4);
    expect(doc.picks.chosen(doc), [1, 4]);
  });

  test("a layer dropped among clipped ones joins them", () {
    final doc = _doc(["new", "base", "top"])..setClipped(2, clipped: true);
    doc.placeLayers([0], at: 2, into: const []);
    expect(_names(doc), ["base", "new", "top"]);
    expect(_clipped(doc), [false, true, true]);
  });

  test("a layer pasted between a base and its clipped layer joins", () {
    final doc = _doc(["base", "top"])..setClipped(1, clipped: true);
    final other = _doc(["new"]);
    doc
      ..active = 0
      ..insertLayers(other.copyLayers([0], (l) => l.name));
    expect(_clipped(doc), [false, true, true]);
  });

  test("layers clipped to a base that is deleted are let go", () {
    for (final several in [true, false]) {
      final doc = _doc(["a", "b", "c"])..setClipped(2, clipped: true);
      if (several) {
        doc.removeLayers([1]);
      } else {
        doc
          ..active = 1
          ..removeLayer();
      }
      expect(_names(doc), ["a", "c"]);
      expect(_clipped(doc), [false, false]);
    }
  });

  test("a base and its clipped layer move together", () {
    final doc = _doc(["x", "base", "top"])..setClipped(2, clipped: true);
    doc.placeLayers([1, 2], at: 0, into: const []);
    expect(_names(doc), ["base", "top", "x"]);
    expect(_clipped(doc), [false, true, false]);
  });

  test("picked layers move together", () {
    final doc = _doc(["a", "b", "c"]);
    for (final i in [1, 2]) {
      doc
        ..active = i
        ..fill(0, 0, 0xFFFF0000);
    }
    final move = doc.startLayersMove([1, 2])!;
    doc.moveGroup(move, 1, 0, fill: 0);
    expect([for (final l in doc.layers) l.pixels[0]], [0, 0, 0]);
    expect(doc.layers[2].pixels[1], 0xFFFF0000);
    doc.undo();
    expect(doc.layers[2].pixels[0], 0xFFFF0000);
  });
}
