import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/layer_art.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:amped_skin_studio/src/graphics/layer_picks.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/graphics/pen_tool.dart";
import "package:amped_skin_studio/src/graphics/selection.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _black = 0xFF000000;
const int _red = 0xFFFF0000;
const int _blue = 0xFF0000FF;
const int _white = 0xFFFFFFFF;

PixelSelection _left() =>
    PixelSelection.rect(8, 8, const PixelRect(0, 0, 4, 8));

/// A clear picture with [base] on the left half of "base", and "top", all
/// blue, clipped to it.
BitmapDocument _clipped(int base) {
  final doc = BitmapDocument.filled(8, 8, 0, isPng: true)..addLayer("base");
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 4; x++) {
      doc.setPixel(x, y, base);
    }
  }
  return doc
    ..addLayer("top")
    ..fill(0, 0, _blue)
    ..setClipped(2, clipped: true);
}

VectorPath _square(double from, double to) => VectorPath([
  SubPath([
    PathPoint(Offset(from, from)),
    PathPoint(Offset(to, from)),
    PathPoint(Offset(to, to)),
    PathPoint(Offset(from, to)),
  ], closed: true),
]);

Future<BitmapDocument> _panel(
  WidgetTester tester,
  BitmapDocument doc, {
  double width = 400,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
      home: Scaffold(
        body: SizedBox(
          width: width,
          child: StatefulBuilder(
            builder: (context, setState) =>
                LayerPanel(document: doc, onChange: (run) => setState(run)),
          ),
        ),
      ),
    ),
  );
  return doc;
}

Future<void> _held(
  WidgetTester tester,
  LogicalKeyboardKey key,
  Finder on,
) async {
  await tester.sendKeyDownEvent(key);
  await tester.tap(on);
  await tester.sendKeyUpEvent(key);
  await tester.pumpAndSettle();
}

/// The studio on a clear picture of 32 pixels with a red square at 4 to 12.
Future<(SkinStudioController, BitmapDocument, Offset Function(num, num))>
_studio(WidgetTester tester) async {
  final c = SkinStudioController(sampleProject(), unsaved: true);
  addTearDown(c.dispose);
  await pumpStudio(tester, c, FakeHost());
  c
    ..createFile("art.png", size: (32, 32))
    ..open("art.png");
  await tester.pumpAndSettle();
  final doc = c.bitmapFor("art.png")!..addLayer("a");
  for (var y = 4; y < 12; y++) {
    for (var x = 4; x < 12; x++) {
      doc.setPixel(x, y, _red);
    }
  }
  c.commit("art.png");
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
  await tester.tapAt(origin + const Offset(1, 1));
  return (c, doc, (num x, num y) => origin + Offset(x + 0.5, y + 0.5) * zoom);
}

Future<void> _drag(WidgetTester tester, Offset from, Offset to) async {
  final drag = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  await drag.moveTo(to);
  await drag.up();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets("moving a whole layer leaves nothing selected, and what went "
      "past the edge comes back", (tester) async {
    final (c, doc, at) = await _studio(tester);
    c.paint.tool = PaintTool.move;
    await tester.pump();
    await _drag(tester, at(8, 8), at(2, 8));
    expect(doc.picks.selection, isNull);
    expect(doc.layerPixel(0, 8), _red);
    await _drag(tester, at(2, 8), at(8, 8));
    expect((doc.layerPixel(4, 8), doc.layerPixel(11, 8)), (_red, _red));
    doc.undo();
    expect((doc.layerPixel(0, 8), doc.layerPixel(11, 8)), (_red, 0));
  });

  testWidgets("a linked mask follows a shape that is moved", (tester) async {
    final (c, doc, at) = await _studio(tester);
    doc
      ..addArt(
        ShapeArt.box(
          ShapeKind.rectangle,
          const Rect.fromLTWH(4, 16, 8, 8),
          stroke: _red,
          fill: _red,
        ),
      )
      ..addMask(from: PixelSelection.rect(32, 32, const PixelRect(4, 16, 8, 8)))
      ..editingMask = false;
    c
      ..commit("art.png")
      ..paint.tool = PaintTool.move;
    await tester.pumpAndSettle();
    await _drag(tester, at(8, 20), at(18, 20));
    final mask = doc.layers.last.mask!.pixels;
    expect((mask[20 * 32 + 18], mask[20 * 32 + 5]), (_white, _black));
  });

  test("merging a clipped layer down keeps to its base", () {
    final doc = _clipped(_red)..mergeDown();
    expect((doc.layerPixel(1, 1), doc.layerPixel(6, 1)), (_blue, 0));
  });

  test("clipping keeps the base's edge and takes the top's color", () {
    expect(_clipped(0x80FF0000).pixel(1, 1), 0x800000FF);
    final faded = _clipped(_red)
      ..active = 1
      ..setOpacity(0.5)
      ..active = 0
      ..fill(0, 0, _white);
    expect(faded.pixel(1, 1), 0xFF8080FF);
  });

  test("a layer added above a clipping base is clipped with the rest", () {
    final doc = _clipped(_red)
      ..active = 1
      ..addLayer("new");
    expect(doc.layers[2].clipped, isTrue);
    expect(doc.pixel(1, 1), _blue);
  });

  test("undo and deleting a layer go back to painting pixels", () {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addLayer("a")
      ..addMask()
      ..addLayer("b");
    doc.editingMask = false;
    doc.beginStep();
    doc.setPixel(0, 0, _red);
    doc
      ..active = 1
      ..editingMask = true
      ..undo();
    expect((doc.active, doc.editingMask), (2, false));
    doc
      ..active = 1
      ..editingMask = true
      ..removeLayer();
    expect(doc.editingMask, isFalse);
  });

  test("the gray view ends when pixels are painted again", () {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addMask(hide: true)
      ..maskView = MaskView.mask;
    doc.editingMask = false;
    expect(doc.maskView, MaskView.picture);
  });

  testWidgets("a layer's mask thumbnail leaves the group's alone, and Ctrl "
      "leaves the layer", (tester) async {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addLayer("a")
      ..addMask(from: _left())
      ..addLayer("b")
      ..groupLayers([1, 2], "G");
    await _panel(tester, doc);
    await tester.tap(find.text("G"));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel("Layer mask"));
    await tester.pumpAndSettle();
    expect(doc.picks.group, isNull);
    doc.active = 2;
    await _held(
      tester,
      LogicalKeyboardKey.controlLeft,
      find.bySemanticsLabel("Layer mask"),
    );
    expect(doc.active, 2);
    expect(doc.picks.takeRequest()!.selection!.bounds!.width, 4);
  });

  testWidgets("a narrow panel holds two masks in groups", (tester) async {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addLayer("a long layer name")
      ..addMask()
      ..workPath = _square(1, 6)
      ..addVectorMask()
      ..addLayer("b")
      ..setClipped(2, clipped: true)
      ..groupLayers([1, 2], "G")
      ..active = 1
      ..group("H")
      ..group("I");
    for (final width in [200.0, 220.0, 280.0]) {
      await _panel(tester, doc, width: width);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: "$width wide");
    }
  });

  test("the pen leaves handles alone, and takes an open run up again", () {
    const path = VectorPath([
      SubPath([
        PathPoint(Offset(2, 2)),
        PathPoint(Offset(10, 2), out: Offset(14, 6)),
      ]),
    ]);
    final pen = Pen();
    final beside = pen.press(path, const Offset(14, 6), reach: 1);
    expect(beside.subpaths.length, 2);
    pen.finish();
    final resumed = pen.press(path, const Offset(2, 2), reach: 1);
    expect(resumed.subpaths.single.points.length, 2);
    final more = pen.press(resumed, const Offset(2, 12), reach: 1);
    expect(more.subpaths.single.points.last.at, const Offset(2, 12));
    expect(more.subpaths.single.points.first.into, const Offset(14, 6));
  });

  test("an empty vector mask hides nothing, and a locked layer keeps its", () {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addLayer("a")
      ..fill(0, 0, _red)
      ..workPath = _square(1, 6)
      ..addVectorMask();
    doc.setPenPath(
      const VectorPath([
        SubPath([PathPoint(Offset(1, 1))]),
      ]),
    );
    expect(doc.pixel(7, 7), _red);
    doc
      ..setPenPath(_square(1, 6))
      ..lockLayer(1, locked: true)
      ..beginPathStep()
      ..setPenPath(_square(2, 3));
    expect(
      doc.layers[1].vector!.path.subpaths.first.points.first.at,
      const Offset(1, 1),
    );
  });

  test("a group's bottom layer cannot be clipped, and a work path alone is "
      "nothing to flatten", () {
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addLayer("a")
      ..addLayer("b")
      ..groupLayers([1, 2], "G");
    expect((doc.canClip(1), doc.canClip(2)), (false, true));
    final flat = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..workPath = _square(1, 6);
    expect((flat.layered, flat.canFlatten), (true, false));
  });

  testWidgets("the eraser paints a mask with the background color", (
    tester,
  ) async {
    final (c, doc, at) = await _studio(tester);
    doc.addMask();
    c
      ..commit("art.png")
      ..paint.background = _black
      ..paint.tool = PaintTool.eraser;
    await tester.pumpAndSettle();
    await tester.tapAt(at(8, 8), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(doc.layers.last.mask!.pixels[8 * 32 + 8], _black);
  });

  test("a soft gradient makes the project file version 2", () {
    final soft = PixelSelection.rect(
      8,
      8,
      const PixelRect(2, 2, 4, 4),
    ).feathered(1)!;
    final doc = BitmapDocument.filled(8, 8, _white, isPng: true)
      ..addArt(
        GradientArt(
          from: Offset.zero,
          to: const Offset(8, 8),
          start: _red,
          end: _blue,
          radial: false,
          within: soft,
        ),
      );
    final file = SkinStudioFile(
      SkinProject.blank(SkinKind.classic, "S"),
      layers: {"a.png": doc.saveLayers()},
    );
    expect(file.version, 2);
  });
}
