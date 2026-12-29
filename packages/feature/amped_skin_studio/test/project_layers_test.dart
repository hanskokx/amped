import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/layer_style.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

const int _white = 0xFFFFFFFF;

void main() {
  test("each picture keeps its own group's mask", () {
    final c = SkinStudioController(sampleProject(), unsaved: true);
    addTearDown(c.dispose);
    for (final (name, size, masked) in [
      ("a.png", 8, true),
      ("b.png", 4, true),
      ("c.png", 4, false),
    ]) {
      c.createFile(name, size: (size, size));
      final doc = c.bitmapFor(name)!
        ..addLayer("top")
        ..group("g");
      if (masked) doc.addMask(group: doc.layers.last.group!.id);
      c.commit(name);
    }
    final read = SkinStudioFile.decode(c.snapshot().encode())!;
    final again = SkinStudioController(read.project, restore: read);
    addTearDown(again.dispose);
    for (final (name, masked) in [
      ("a.png", true),
      ("b.png", true),
      ("c.png", false),
    ]) {
      final doc = again.bitmapFor(name)!;
      expect(doc.layers, hasLength(2), reason: name);
      expect(doc.layers.last.group!.mask != null, masked, reason: name);
    }
  });

  for (final (what, change) in <(String, void Function(BitmapDocument))>[
    (
      "style",
      (doc) => doc.setStyle(
        LayerStyle({EffectKind.stroke: LayerEffect.of(EffectKind.stroke)}),
      ),
    ),
    ("blend", (doc) => doc.setBlend(LayerBlend.multiply)),
  ]) {
    test("a hidden layer's $what is a change to save", () {
      final c = SkinStudioController(sampleProject(), unsaved: true);
      addTearDown(c.dispose);
      c.createFile("a.png", size: (4, 4));
      final doc = c.bitmapFor("a.png")!
        ..addLayer("top")
        ..fill(0, 0, _white)
        ..showLayer(1, visible: false);
      c
        ..commit("a.png")
        ..markSaved();
      expect(c.isDirty("a.png"), isFalse);
      change(doc);
      c.commit("a.png");
      expect(c.isDirty("a.png"), isTrue);
    });
  }
}
