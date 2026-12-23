import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _red = 0xFFFF0000;

void main() {
  test("layers blend with those under them, and keep how", () {
    expect(LayerBlend.multiply.mix(128, 128), 64);
    expect(LayerBlend.screen.mix(128, 128), 192);
    expect(LayerBlend.overlay.mix(200, 64), 100);
    expect(LayerBlend.overlay.mix(64, 200), 173);
    expect(LayerBlend.darken.mix(10, 20), 10);
    expect(LayerBlend.lighten.mix(10, 20), 20);

    final doc = BitmapDocument.filled(1, 1, 0xFF808080)
      ..addLayer("Top")
      ..beginStep()
      ..setPixel(0, 0, 0xFF808080);
    doc.setBlend(LayerBlend.multiply);
    expect(doc.pixel(0, 0), 0xFF404040);
    final saved = doc.saveLayers();
    expect(saved.last.blend, "multiply");
    final again = BitmapDocument.filled(1, 1, 0xFF000000)..loadLayers(saved);
    expect(again.pixel(0, 0), 0xFF404040);
    doc.mergeDown();
    expect(doc.pixel(0, 0), 0xFF404040);
  });

  testWidgets("strokes mirror, a layer blends and words are drawn", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("cbuttons.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final doc = c.bitmapFor("cbuttons.bmp")!;
    final canvas = find
        .descendant(
          of: find.byType(BitmapEditor),
          matching: find.byWidgetPredicate(
            (w) => w is Listener && w.child is CustomPaint,
          ),
        )
        .first;
    Offset at(int x, int y) =>
        tester.getTopLeft(canvas) + Offset(x * 4 + 2, y * 4 + 2);

    c.paint.color = _red;
    await tester.pump();
    await tester.tap(find.byTooltip("Mirror left and right"));
    await tester.tap(find.byTooltip("Mirror top and bottom"));
    await tester.pump();
    await tester.tapAt(at(1, 1));
    await tester.pump();
    for (final (x, y) in [
      (1, 1),
      (doc.width - 2, 1),
      (1, doc.height - 2),
      (doc.width - 2, doc.height - 2),
    ]) {
      expect(doc.pixel(x, y), _red);
    }

    await tester.tapAt(at(30, 10));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
    await tester.pump();
    expect(c.paint.tool, PaintTool.text);
    await tester.tapAt(at(4, 4));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, "Hi");
    await tester.drag(find.byType(Slider).last, const Offset(20, 0));
    await tester.runAsync(() async {
      await tester.tap(find.text("Apply"));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(doc.layers.last.name, "Hi");
    expect(doc.layers.last.pixels.where((p) => p == _red), isNotEmpty);
  });
}
