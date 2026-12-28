import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:amped_skin_studio/src/graphics/layer_picks.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/graphics/pen_tool.dart";
import "package:amped_skin_studio/src/graphics/selection.dart";
import "package:amped_skin_studio/src/graphics/selection_painter.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _black = 0xFF000000;
const int _red = 0xFFFF0000;
const int _blue = 0xFF0000FF;
const int _white = 0xFFFFFFFF;

VectorPath _square(double from, double to) => VectorPath([
  SubPath([
    PathPoint(Offset(from, from)),
    PathPoint(Offset(to, from)),
    PathPoint(Offset(to, to)),
    PathPoint(Offset(from, to)),
  ], closed: true),
]);

/// White under "a", red at (1, 1), and "b", blue at (2, 2), grouped.
BitmapDocument _grouped() {
  final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
    ..addLayer("a")
    ..setPixel(1, 1, _red)
    ..addLayer("b")
    ..setPixel(2, 2, _blue)
    ..groupLayers([1, 2], "G");
  return doc;
}

Future<void> _panel(WidgetTester tester, BitmapDocument doc) =>
    tester.pumpWidget(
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

Future<void> _dragTo(WidgetTester tester, Finder from, Finder to) async {
  final target = tester.getCenter(to);
  final drag = await tester.startGesture(tester.getCenter(from));
  await tester.pump(const Duration(milliseconds: 50));
  await drag.moveTo(target);
  await tester.pump(const Duration(milliseconds: 50));
  await drag.up();
  await tester.pumpAndSettle();
}

void main() {
  test("a group moves as one, with what is linked to it", () {
    final doc = _grouped();
    final id = doc.layers[1].group!.id;
    doc
      ..addMask(
        group: id,
        from: PixelSelection.rect(8, 8, const PixelRect(0, 0, 4, 4)),
      )
      ..editingMask = false;
    final move = doc.startGroupMove(id)!;
    doc.moveGroup(move, -3, 0, fill: 0);
    expect(doc.layers[1].pixels[9], 0);
    doc.moveGroup(move, 2, 1, fill: 0);
    expect(
      (doc.layers[1].pixels[2 * 8 + 3], doc.layers[2].pixels[3 * 8 + 4]),
      (_red, _blue),
    );
    // Off the edge and back again lost nothing, and the mask came along.
    expect(doc.layers[1].group!.mask!.pixels[4 * 8 + 5], _white);
    expect(doc.layers[1].group!.mask!.pixels[0], _white);
    expect(doc.layers[0].pixels[0], _white);
    doc.undo();
    doc.undo();
    expect(doc.layers[1].pixels[9], _red);
  });

  test("an unlinked group mask stays, and a locked member holds the group", () {
    final doc = _grouped();
    final id = doc.layers[1].group!.id;
    doc
      ..addMask(
        group: id,
        from: PixelSelection.rect(8, 8, const PixelRect(0, 0, 4, 4)),
      )
      ..setMask(group: id, linked: false);
    doc.moveGroup(doc.startGroupMove(id)!, 2, 0, fill: 0);
    expect(doc.layers[1].group!.mask!.pixels[3], _white);
    doc.lockLayer(2, locked: true);
    expect(doc.startGroupMove(id), isNull);
  });

  testWidgets("the move tool drags the picked group", (tester) async {
    final c = SkinStudioController(sampleProject(), unsaved: true);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c
      ..createFile("art.png", size: (32, 32))
      ..open("art.png");
    await tester.pumpAndSettle();
    final doc = c.bitmapFor("art.png")!
      ..addLayer("a")
      ..setPixel(4, 4, _red)
      ..addLayer("b")
      ..setPixel(8, 8, _blue)
      ..groupLayers([1, 2], "G");
    c
      ..commit("art.png")
      ..paint.tool = PaintTool.move;
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(LayerPanel), matching: find.text("G")),
    );
    await tester.pumpAndSettle();
    final canvas = find
        .descendant(
          of: find.byType(BitmapEditor),
          matching: find.byWidgetPredicate(
            (w) => w is Listener && w.child is CustomPaint,
          ),
        )
        .first;
    final origin = tester.getTopLeft(canvas);
    final zoom = tester.getSize(canvas).width / doc.width;
    Offset at(num x, num y) => origin + Offset(x + 0.5, y + 0.5) * zoom;
    final drag = await tester.startGesture(
      at(16, 16),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveTo(at(19, 16));
    await drag.up();
    await tester.pumpAndSettle();
    expect(
      (doc.layers[1].pixels[4 * 32 + 7], doc.layers[2].pixels[8 * 32 + 11]),
      (_red, _blue),
    );
  });

  test("a vector mask reveals or hides all until something is drawn", () {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addLayer("a")
      ..fill(0, 0, _red)
      ..addEmptyVectorMask(hide: true);
    expect((doc.pixel(4, 4), doc.editingVector), (_white, true));
    final bytes = SkinStudioFile(
      SkinProject.blank(SkinKind.classic, "S"),
      layers: {"a.png": doc.saveLayers()},
    ).encode();
    final again = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..loadLayers(SkinStudioFile.decode(bytes)!.layers["a.png"]!);
    expect(again.pixel(4, 4), _white);
    doc.setPenPath(_square(2, 6));
    expect((doc.pixel(4, 4), doc.pixel(0, 0)), (_red, _white));
    doc
      ..removeVectorMask()
      ..addEmptyVectorMask();
    expect(doc.pixel(0, 0), _red);
  });

  test("Shift keeps the pen to steps of 45 degrees", () {
    final pen = Pen();
    var path = pen.press(const VectorPath([]), const Offset(10, 10), reach: 1);
    pen.release();
    path = pen.press(path, const Offset(20, 12), reach: 1, constrain: true);
    expect(path.subpaths.single.points.last.at.dy, 10);
    path = pen.drag(path, const Offset(26, 15), constrain: true);
    final point = path.subpaths.single.points.last;
    expect(point.out!.dx - point.at.dx, point.out!.dy - point.at.dy);
  });

  testWidgets("group and vector masks are dragged to other places", (
    tester,
  ) async {
    final doc = _grouped()..addLayer("c");
    final id = doc.layers[1].group!.id;
    doc
      ..active = 3
      ..ungroup()
      ..addMask(group: id)
      ..editingMask = false;
    await _panel(tester, doc);
    await tester.pumpAndSettle();
    final top = doc.layers.last.name;
    await _dragTo(
      tester,
      find.bySemanticsLabel("Group mask"),
      find.text(top),
    );
    expect(doc.layers.last.mask, isNotNull);
    expect(doc.groupById(id)!.mask, isNull);
    doc
      ..workPath = _square(1, 6)
      ..addVectorMask();
    await _panel(tester, doc);
    await tester.pumpAndSettle();
    await _dragTo(
      tester,
      find.bySemanticsLabel("Vector mask"),
      find.text("G"),
    );
    expect(doc.groupById(id)!.vector, isNotNull);
    expect(doc.layers.last.vector, isNull);
  });

  test("a vector mask is rasterized into a layer mask", () {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addLayer("a")
      ..fill(0, 0, _red)
      ..workPath = _square(2, 6)
      ..addVectorMask()
      ..setVectorMask(feather: 1)
      ..rasterizeVectorMask();
    expect(doc.layers[1].vector, isNull);
    expect(doc.layers[1].mask!.feather, 1);
    expect(doc.layers[1].mask!.pixels[0], _black);
    // With a mask there already, what either hides stays hidden.
    doc
      ..setMask(feather: 0)
      ..workPath = _square(0, 4)
      ..addVectorMask()
      ..rasterizeVectorMask();
    final mask = doc.layers[1].mask!.pixels;
    expect(
      (mask[3 * 8 + 3], mask[5 * 8 + 5], mask[1 * 8 + 1]),
      (_white, _black, _black),
    );
    doc.undo();
    expect(doc.layers[1].vector, isNotNull);
  });

  testWidgets("a picked group is what is selected, faded and deleted", (
    tester,
  ) async {
    final doc = _grouped();
    final id = doc.layers[1].group!.id;
    await _panel(tester, doc);
    await tester.tap(find.text("G"));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    final selected = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((tile) => tile.selected)
        .toList();
    expect(selected, [true, false, false, false]);
    final field = find.byKey(const ValueKey("layer opacity"));
    await tester.enterText(field, "37");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(doc.groupById(id)!.opacity, 0.37);
    await tester.tap(find.byTooltip("Delete group"));
    await tester.pumpAndSettle();
    expect(doc.layers, hasLength(1));
  });

  testWidgets("the move tool boxes the layer, or the whole group", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject(), unsaved: true);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c
      ..createFile("art.png", size: (32, 32))
      ..open("art.png");
    await tester.pumpAndSettle();
    c.bitmapFor("art.png")!
      ..addLayer("a")
      ..setPixel(4, 4, _red)
      ..addLayer("b")
      ..setPixel(8, 9, _blue);
    c
      ..commit("art.png")
      ..paint.tool = PaintTool.move;
    await tester.pumpAndSettle();
    Rect? boxed() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.foregroundPainter)
        .whereType<SelectionPainter>()
        .single
        .bounds;
    expect(boxed(), const Rect.fromLTRB(8, 9, 9, 10));
    final doc = c.bitmapFor("art.png")!..groupLayers([1, 2], "G");
    c.commit("art.png");
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(LayerPanel), matching: find.text("G")),
    );
    await tester.pumpAndSettle();
    expect(boxed(), const Rect.fromLTRB(4, 4, 9, 10));
    expect(doc.layers, hasLength(3));
  });

  testWidgets("a mask is shown alone from its menu and the notice", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject(), unsaved: true);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c
      ..createFile("art.png", size: (32, 32))
      ..open("art.png");
    await tester.pumpAndSettle();
    final doc = c.bitmapFor("art.png")!
      ..addLayer("a")
      ..addMask()
      ..editingMask = false;
    c.commit("art.png");
    await tester.pumpAndSettle();
    expect(find.text("Show mask only"), findsNothing);
    await tester.tap(
      find.bySemanticsLabel("Layer mask"),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("Show mask only"));
    await tester.pumpAndSettle();
    expect((doc.editingMask, doc.maskView), (true, MaskView.mask));
    await tester.tap(find.text("Show the picture"));
    await tester.pumpAndSettle();
    expect(doc.maskView, MaskView.picture);
  });

  test("a blank vector mask switches between revealing and hiding all", () {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addLayer("a")
      ..fill(0, 0, _red)
      ..addEmptyVectorMask(hide: true)
      ..addEmptyVectorMask();
    expect(doc.pixel(4, 4), _red);
    doc.addEmptyVectorMask(hide: true);
    expect(doc.pixel(4, 4), _white);
    doc
      ..setPenPath(_square(2, 6))
      ..addEmptyVectorMask();
    expect(doc.pixel(4, 4), _red);
    expect(doc.pixel(0, 0), _white);
  });

  test("the pen says when a press would close the path", () {
    final pen = Pen();
    var path = const VectorPath([]);
    for (final at in const [Offset(2, 2), Offset(9, 2), Offset(9, 9)]) {
      path = pen.press(path, at, reach: 1);
      pen.release();
    }
    expect(
      pen.closing(path, const Offset(2.5, 2), reach: 1),
      const Offset(2, 2),
    );
    expect(pen.closing(path, const Offset(5, 5), reach: 1), isNull);
  });

  test("the brush grades its edge, and the pencil does not", () {
    int edges(bool smooth) {
      final doc = BitmapDocument.filled(16, 16, _white, isPng: true)
        ..beginStep()
        ..stamp(8, 8, _black, size: 6, round: true, smooth: smooth);
      var grays = 0;
      for (var y = 0; y < 16; y++) {
        for (var x = 0; x < 16; x++) {
          final color = doc.pixel(x, y);
          if (color != _white && color != _black) grays++;
        }
      }
      expect(doc.pixel(8, 8), _black);
      return grays;
    }

    expect(edges(false), 0);
    expect(edges(true), greaterThan(0));
  });
}
