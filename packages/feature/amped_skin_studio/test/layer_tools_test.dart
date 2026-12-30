import "dart:math";

import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/layer_art.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:amped_skin_studio/src/graphics/layer_picks.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _black = 0xFF000000;
const int _red = 0xFFFF0000;
const int _white = 0xFFFFFFFF;

BitmapDocument _doc() => BitmapDocument.filled(8, 8, _white, isPng: true);

void main() {
  test("a locked layer is not drawn on, moved or deleted", () {
    final doc = _doc()
      ..addLayer("a")
      ..lockLayer(1, locked: true)
      ..beginStep()
      ..setPixel(0, 0, _red)
      ..fill(1, 1, _red)
      ..stamp(2, 2, _red, size: 3, hardness: 0)
      ..removeLayer()
      ..moveLayer(-1)
      ..setOpacity(0.5)
      ..addMask()
      ..renameLayer(1, "b");
    expect(doc.toRgba(), _doc().toRgba());
    expect(doc.layers, hasLength(2));
    expect(doc.layers[1].name, "a");
    expect(doc.layers[1].mask, isNull);
    final saved = SkinStudioFile(
      SkinProject.blank(SkinKind.classic, "Sample"),
      layers: {"a.png": doc.saveLayers()},
    ).encode();
    final again = _doc()
      ..loadLayers(SkinStudioFile.decode(saved)!.layers["a.png"]!);
    expect(again.locked, isTrue);
  });

  test("picked layers are grouped together, and a group taken apart", () {
    final doc = _doc()
      ..addLayer("a")
      ..addLayer("b")
      ..addLayer("c")
      ..groupLayers([0, 2], "G");
    // The bottom one moves up to the other.
    expect(doc.layers.map((l) => l.name), ["a", "", "b", "c"]);
    expect(doc.layers.map((l) => l.group?.id), [null, 1, 1, null]);
    doc
      ..renameGroup(1, "Frame")
      ..dissolveGroup(1);
    expect(doc.layers.map((l) => l.group), everyElement(isNull));
  });

  test("a mask is looked at tinted red, or alone in gray", () {
    final doc = _doc()
      ..addLayer("a")
      ..fill(0, 0, _red)
      ..addMask()
      ..beginStep()
      ..setPixel(1, 1, _black);
    expect(doc.pixel(1, 1), _white);
    expect(doc.shown(1, 1), _white, reason: "drawn on, the result shows");
    doc.picks.view = MaskView.overlay;
    expect(doc.shown(1, 1), 0xFFFF8080);
    expect(doc.shown(2, 2), _red);
    doc.picks.view = MaskView.mask;
    expect((doc.shown(1, 1), doc.shown(2, 2)), (_black, _white));
  });

  test("a turned shape keeps its box turned with it", () {
    final shape = ShapeArt.box(
      ShapeKind.rectangle,
      const Rect.fromLTWH(4, 8, 12, 4),
      stroke: _red,
      fill: _red,
    );
    final turned = shape.rotated(pi / 2);
    expect(turned.bounds.width, closeTo(4, 1e-9));
    expect(turned.bounds.height, closeTo(12, 1e-9));
    expect((turned.corners[0] - turned.points[0]).distance, closeTo(0, 1e-9));
    expect(turned.render(20, 20)[5 * 20 + 9], _red);
    // Stretched along its own sides, the far corner staying.
    final wider = turned.stretched(2, turned.corners[2] + const Offset(0, 4));
    expect((wider.corners[0] - turned.corners[0]).distance, closeTo(0, 1e-9));
    expect(wider.bounds.height, closeTo(16, 1e-9));
    final again = LayerArt.fromJson(turned.toJson(), 20, 20)! as ShapeArt;
    expect(again.angle, turned.angle);
    final oval = ShapeArt.box(
      ShapeKind.ellipse,
      const Rect.fromLTWH(4, 8, 12, 4),
      stroke: _red,
      fill: _red,
    ).rotated(pi / 2);
    expect(oval.render(20, 20)[5 * 20 + 9], _red);
  });

  testWidgets("the blend modes are listed as compactly as a menu", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("volume.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    await pickView(tester, "Preview");
    await tester.tap(find.byType(StudioDropdown<LayerBlend>));
    await tester.pumpAndSettle();
    final step =
        tester.getCenter(find.text("Screen")).dy -
        tester.getCenter(find.text("Multiply")).dy;
    expect(step, lessThan(40));
    await tester.tap(find.text("Screen"));
    await tester.pumpAndSettle();
    final doc = c.bitmapFor("volume.bmp")!;
    expect(doc.layers.last.blend, LayerBlend.screen);
  });

  testWidgets("layers are renamed, picked, grouped and locked in the panel", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("volume.bmp");
    addTearDown(c.dispose);
    final doc = c.bitmapFor("volume.bmp")!
      ..addArt(
        ShapeArt.box(
          ShapeKind.triangle,
          const Rect.fromLTWH(1, 1, 6, 6),
          stroke: _red,
        ),
      );
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    await pickView(tester, "Preview");
    Finder row(String name) => find.descendant(
      of: find.byType(LayerPanel),
      matching: find.text(name),
    );
    Future<void> settle() => tester.pumpAndSettle();
    // The shape's layer is named for its shape.
    await tester.ensureVisible(row("Triangle"));
    await settle();
    await tester.tap(row("Triangle"));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(row("Triangle"));
    await settle();
    await tester.enterText(find.byType(TextField).last, "Roof");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle();
    expect(doc.layers[1].name, "Roof");

    await tester.tap(row("Roof"), buttons: kSecondaryMouseButton);
    await settle();
    await tester.tap(find.text("Rename"));
    await settle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle();
    expect(doc.layers[1].name, "Roof");

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tap(row("Background"));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await settle();
    // Tests run as Android, where the command key is Control.
    const command = LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(command);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.sendKeyUpEvent(command);
    await settle();
    expect(doc.layers.map((l) => l.group?.id), [1, 1]);
    await tester.sendKeyDownEvent(command);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(command);
    await settle();
    expect(doc.layers.map((l) => l.group), everyElement(isNull));

    final lock = find.descendant(
      of: find.byType(LayerPanel),
      matching: find.byTooltip("Lock layer"),
    );
    await tester.tap(lock.first);
    await settle();
    expect(doc.layers[1].locked, isTrue);
  });
}
