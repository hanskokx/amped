import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/layer_art.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/graphics/selection.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _black = 0xFF000000;
const int _red = 0xFFFF0000;
const int _white = 0xFFFFFFFF;

BitmapDocument _doc() => BitmapDocument.filled(8, 8, _white, isPng: true);

List<int?> _groups(BitmapDocument doc) => [
  for (final layer in doc.layers) layer.group?.id,
];

void main() {
  test("a group is hidden and faded as one, and stays together", () {
    final doc = _doc()
      ..addLayer("a")
      ..fill(0, 0, _black)
      ..addLayer("b")
      ..fill(0, 0, _black)
      ..groupLayers([1, 2], "G");
    expect(_groups(doc), [null, 1, 1]);
    // Two black layers faded as one are half gray, not a quarter.
    doc.setGroupOpacity(1, 0.5);
    expect(doc.pixel(0, 0), 0xFF808080);
    doc.showGroup(1, visible: false);
    expect(doc.pixel(0, 0), _white);
    doc
      ..showGroup(1, visible: true)
      ..addLayer("c");
    expect(_groups(doc), [null, 1, 1, 1], reason: "added inside the group");
    doc.moveLayerTo(3, 0);
    expect(_groups(doc), [null, null, 1, 1], reason: "moved out of it");
    doc.moveLayerTo(0, 2);
    expect(_groups(doc), [null, 1, 1, 1], reason: "moved between two");
    doc
      ..active = 2
      ..ungroup();
    expect(_groups(doc), [null, 1, 1, null]);
    doc.moveLayer(-1);
    expect(_groups(doc), [null, 1, 1, 1], reason: "back between two");
    doc.undo();
    expect(_groups(doc), [null, 1, 1, null]);
  });

  test("a mask hides what is painted black on it", () {
    final doc = _doc()
      ..addLayer("a")
      ..fill(0, 0, _red)
      ..addMask();
    expect(doc.editingMask, isTrue);
    expect(doc.pixel(2, 2), _red);
    doc
      ..beginStep()
      ..setPixel(2, 2, _black)
      // A color is taken as its gray, and nothing as white.
      ..setPixel(3, 3, _red)
      ..setPixel(4, 4, 0);
    expect(doc.pixel(2, 2), _white);
    expect(doc.pixel(3, 3), isNot(anyOf(_red, _white)));
    expect(doc.pixel(4, 4), _red);
    expect(doc.layers[1].pixels[2 * 8 + 2], _red, reason: "kept, only hidden");
    doc.applyMask();
    expect(doc.layers[1].mask, isNull);
    expect(doc.layers[1].pixels[2 * 8 + 2] >>> 24, 0);
    doc
      ..undo()
      ..removeMask();
    expect(doc.pixel(2, 2), _red);
    doc.addMask(from: PixelSelection.rect(8, 8, const PixelRect(0, 0, 2, 2)));
    expect(doc.pixel(1, 1), _red);
    expect(doc.pixel(5, 5), _white);
  });

  test("groups, masks and art come back from a project file", () {
    final doc = _doc()
      ..addArt(
        ShapeArt.box(
          ShapeKind.ellipse,
          const Rect.fromLTWH(1, 1, 6, 6),
          stroke: _red,
        ),
      )
      ..addArt(
        GradientArt(
          from: Offset.zero,
          to: const Offset(8, 8),
          start: _red,
          end: _black,
          within: PixelSelection.rect(8, 8, const PixelRect(0, 0, 4, 4)),
        ),
      )
      ..groupLayers([1, 2], "G")
      ..addMask();
    final saved = SkinStudioFile(
      SkinProject.blank(SkinKind.classic, "Sample"),
      layers: {"a.png": doc.saveLayers()},
    ).encode();
    final again = _doc();
    expect(
      again.loadLayers(SkinStudioFile.decode(saved)!.layers["a.png"]!),
      isTrue,
    );
    expect(_groups(again), [null, 1, 1]);
    expect(again.layers[1].art, isA<ShapeArt>());
    expect((again.layers[2].art! as GradientArt).within!.bounds!.width, 4);
    expect(again.layers[2].mask, isNotNull);
    expect(again.toRgba(), doc.toRgba());
    expect(LayerArt.fromJson(const {"type": "shape"}, 8, 8), isNull);
  });

  testWidgets("layers are grouped and masked from the panel", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("volume.bmp");
    addTearDown(c.dispose);
    final doc = c.bitmapFor("volume.bmp")!..addLayer("Top");
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    await pickView(tester, "Preview");
    Future<void> press(String tooltip) async {
      final button = find.descendant(
        of: find.byType(LayerPanel),
        matching: find.byTooltip(tooltip),
      );
      await tester.ensureVisible(button.first);
      await tester.pumpAndSettle();
      await tester.tap(button.first);
      await tester.pumpAndSettle();
    }

    await press("Put in a new group");
    expect(_groups(doc), [null, 1]);
    expect(find.text("Group 1"), findsOneWidget);
    await press("Collapse group");
    expect(find.text("Top"), findsNothing);
    await press("Expand group");
    await press("Hide group");
    expect(doc.layers.last.group!.visible, isFalse);
    await press("Show group");
    await tester.tap(
      find.descendant(of: find.byType(LayerPanel), matching: find.text("Top")),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("Take out of the group"));
    await tester.pumpAndSettle();
    expect(_groups(doc), [null, null]);

    await press("Add a layer mask");
    expect(doc.editingMask, isTrue);
    await pickMenu(tester, "Layer", ["Layer mask", "Apply the mask"]);
    expect(doc.layers.last.mask, isNull);
    await press("Add a layer mask");
    await press("Remove the mask");
    expect(doc.layers.last.mask, isNull);
    expect(c.isDirty("volume.bmp"), isTrue);
  });
}
