import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/bitmap_painter.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:amped_skin_studio/src/graphics/layer_picks.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

BitmapPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<BitmapPainter>()
    .first;

Future<SkinStudioController> _open(
  WidgetTester tester,
  String path,
  (int, int) size,
) async {
  final c = SkinStudioController(sampleProject(), unsaved: true);
  addTearDown(c.dispose);
  await pumpStudio(tester, c, FakeHost());
  c
    ..createFile(path, size: size)
    ..open(path);
  await tester.pumpAndSettle();
  return c;
}

void main() {
  test("the brush is in hand to start with, as the tool strip shows", () {
    final paint = PaintState();
    addTearDown(paint.dispose);
    expect(paint.tool, PaintTool.brush);
    expect(paint.tool, paint.strokeTool);
  });

  testWidgets("picking a group stops drawing on a mask", (tester) async {
    final doc = BitmapDocument.filled(8, 8, 0xFFFFFFFF, isPng: true)
      ..addLayer("a")
      ..addLayer("b")
      ..groupLayers([1, 2], "G")
      ..addMask();
    expect(doc.editingMask, isTrue);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) =>
                LayerPanel(document: doc, onChange: (run) => setState(run)),
          ),
        ),
      ),
    );
    await tester.tap(find.text("G"));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(doc.editingMask, isFalse);
    expect(find.byTooltip("Delete group"), findsOneWidget);
  });

  test("Group takes the active layer alone", () {
    final doc = BitmapDocument.filled(8, 8, 0xFFFFFFFF, isPng: true)
      ..addLayer("a")
      ..group("G");
    expect(doc.layers[0].group, isNull);
    expect(doc.layers[1].group!.name, "G");
  });

  testWidgets("a layer dropped under a folder's heading goes into it", (
    tester,
  ) async {
    final doc = BitmapDocument.filled(8, 8, 0xFFFFFFFF, isPng: true)
      ..addLayer("a")
      ..addLayer("b")
      ..group("G");
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) =>
                LayerPanel(document: doc, onChange: (run) => setState(run)),
          ),
        ),
      ),
    );
    // The rows are the heading, b, a and the background: a goes up one, to
    // between the heading and b.
    tester
        .widget<ReorderableListView>(find.byType(ReorderableListView))
        .onReorderItem!(2, 1);
    await tester.pumpAndSettle();
    // Under the heading is the top of the folder.
    expect([for (final layer in doc.layers) layer.name].skip(1), ["b", "a"]);
    expect(doc.layers[1].group!.name, "G");
    expect(doc.layers[2].group?.id, doc.layers[1].group!.id);
  });

  testWidgets("the part map shows with the select tool, not over a mask", (
    tester,
  ) async {
    final c = await _open(tester, "main.bmp", (275, 116));
    expect(_painter(tester).parts, isEmpty);
    c.paint.tool = PaintTool.select;
    await tester.pumpAndSettle();
    expect(_painter(tester).parts, isNotEmpty);
    final doc = c.bitmapFor("main.bmp")!
      ..addMask()
      ..maskView = MaskView.mask;
    c.commit("main.bmp");
    await tester.pumpAndSettle();
    expect(doc.maskView, MaskView.mask);
    expect(_painter(tester).parts, isEmpty);
  });

  testWidgets("a picture opens whole, and follows the room until zoomed", (
    tester,
  ) async {
    await _open(tester, "art.png", (600, 100));
    double room() => tester.getSize(find.byType(BitmapEditor)).width;
    int zoom() => _painter(tester).zoom;
    expect(600 * zoom(), lessThanOrEqualTo(room()));
    final opened = zoom();
    tester.view.physicalSize = Size(
      tester.view.physicalSize.width * 2,
      tester.view.physicalSize.height,
    );
    await tester.pumpAndSettle();
    expect(zoom(), greaterThan(opened));
  });

  testWidgets("a small picture opens at four times its size", (tester) async {
    await _open(tester, "art.png", (8, 8));
    expect(_painter(tester).zoom, 4);
  });
}
