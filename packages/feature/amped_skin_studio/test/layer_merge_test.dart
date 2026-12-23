import "package:amped_skin_studio/src/graphics/bitmap_document.dart";
import "package:flutter_test/flutter_test.dart";

const int _red = 0xFFFF0000;
const int _blue = 0xFF0000FF;
const int _black = 0xFF000000;

void main() {
  test("layers are copied, joined downward and flattened", () {
    final doc = BitmapDocument.filled(2, 1, _black)
      ..addLayer("Dots")
      ..beginStep()
      ..setPixel(0, 0, _red);
    doc.duplicateLayer("Dots copy");
    expect(doc.layers.map((l) => l.name), ["", "Dots", "Dots copy"]);
    expect(doc.active, 2);
    doc
      ..beginStep()
      ..setPixel(1, 0, _blue);

    doc.mergeDown();
    expect(doc.layers, hasLength(2));
    expect(doc.active, 1);
    expect(doc.pixel(0, 0), _red);
    expect(doc.pixel(1, 0), _blue);
    doc.mergeDown();
    expect(doc.layers, hasLength(1));
    expect(doc.pixel(1, 0), _blue);
    expect(doc.canMergeDown, isFalse);
    doc.mergeDown();

    doc.undo();
    doc.undo();
    expect(doc.layers, hasLength(3));
    doc.flatten();
    expect(doc.layers, hasLength(1));
    expect(doc.pixel(0, 0), _red);
    expect(doc.pixel(1, 0), _blue);
    doc.flatten();
    doc.undo();
    expect(doc.layers, hasLength(3));
  });

  test("a hidden or locked layer is not joined", () {
    final doc = BitmapDocument.filled(1, 1, _black)..addLayer("Top");
    doc.showLayer(1, visible: false);
    expect(doc.canMergeDown, isFalse);
    doc.showLayer(1, visible: true);
    doc.lockLayer(0, locked: true);
    expect(doc.canMergeDown, isFalse);
  });
}
