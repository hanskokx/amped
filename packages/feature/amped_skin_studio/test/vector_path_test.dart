import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/graphics/pixel_transform.dart";
import "package:amped_skin_studio/src/graphics/selection.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _red = 0xFFFF0000;
const int _white = 0xFFFFFFFF;

/// A closed square from ([from], [from]) to ([to], [to]).
VectorPath _square(double from, double to) => VectorPath([
  SubPath([
    PathPoint(Offset(from, from)),
    PathPoint(Offset(to, from)),
    PathPoint(Offset(to, to)),
    PathPoint(Offset(from, to)),
  ], closed: true),
]);

BitmapDocument _doc() => BitmapDocument.filled(16, 16, _white, isPng: true)
  ..addLayer("a")
  ..fill(0, 0, _red);

BitmapDocument _again(BitmapDocument doc) {
  final bytes = SkinStudioFile(
    SkinProject.blank(SkinKind.classic, "Sample"),
    layers: {"a.png": doc.saveLayers()},
  ).encode();
  final again = BitmapDocument.filled(16, 16, _white, isPng: true);
  expect(
    again.loadLayers(SkinStudioFile.decode(bytes)!.layers["a.png"]!),
    isTrue,
  );
  return again;
}

void main() {
  test("a path covers its inside, softly on a part pixel", () {
    final covered = _square(2, 6.5).coverage(16, 16);
    expect(covered[3 * 16 + 3], 255);
    expect(covered[0], 0);
    expect(covered[3 * 16 + 6], inInclusiveRange(120, 135));
  });

  test("a curve bulges toward its handles, and a stroke follows the line", () {
    const curved = VectorPath([
      SubPath([
        PathPoint(Offset(2, 8), out: Offset(2, 0)),
        PathPoint(Offset(14, 8), into: Offset(14, 0)),
      ], closed: true),
    ]);
    final covered = curved.coverage(16, 16);
    expect(covered[4 * 16 + 8], 255);
    expect(covered[10 * 16 + 8], 0);
    final stroke = _square(4, 12).strokeCoverage(16, 16, 2);
    expect(stroke[4 * 16 + 8], 255);
    expect(stroke[8 * 16 + 8], 0);
  });

  test("a path's points come back from JSON", () {
    const path = VectorPath([
      SubPath([
        PathPoint(Offset(1, 2), into: Offset(0, 2), out: Offset(3, 2)),
        PathPoint(Offset(5, 6)),
      ]),
    ]);
    final back = VectorPath.fromJson(path.toJson())!;
    expect(back.toJson(), path.toJson());
    expect(VectorPath.fromJson(const {"subpaths": 3}), isNull);
  });

  test("a vector mask hides what is outside its path", () {
    final doc = _doc()
      ..workPath = _square(4, 12)
      ..addVectorMask();
    expect((doc.pixel(8, 8), doc.pixel(1, 1)), (_red, _white));
    doc.setVectorMask(enabled: false);
    expect(doc.pixel(1, 1), _red);
    doc.setVectorMask(enabled: true, density: 0);
    expect(doc.pixel(1, 1), _red);
    doc.setVectorMask(density: 1);
    final again = _again(doc);
    expect((again.pixel(8, 8), again.pixel(1, 1)), (_red, _white));
    expect(again.workPath, isNotNull);
    doc.removeVectorMask();
    expect(doc.pixel(1, 1), _red);
  });

  test("a group can have a vector mask", () {
    final doc = _doc()
      ..addLayer("b")
      ..groupLayers([1, 2], "G");
    final id = doc.layers[1].group!.id;
    doc
      ..workPath = _square(4, 12)
      ..addVectorMask(group: id);
    expect(doc.pixel(1, 1), _white);
    expect(_again(doc).pixel(1, 1), _white);
  });

  test("a path is filled, stroked and taken as a selection", () {
    final doc = _doc()..workPath = _square(4, 12);
    doc.fillPath(0xFF0000FF);
    expect((doc.layerPixel(8, 8), doc.layerPixel(1, 1)), (0xFF0000FF, _red));
    doc.strokePath(_white, 2);
    expect((doc.layerPixel(4, 8), doc.layerPixel(8, 8)), (_white, 0xFF0000FF));
    expect(doc.pathSelection()!.bounds, const PixelRect(4, 4, 8, 8));
    doc.undo();
    expect(doc.layerPixel(4, 8), 0xFF0000FF);
  });

  test("resizing the canvas takes the paths along", () {
    final doc = _doc()
      ..workPath = _square(4, 12)
      ..addVectorMask()
      ..resizeCanvas(20, 20, dx: 2, dy: 2, fill: _white);
    expect(doc.workPath!.subpaths.first.points.first.at, const Offset(6, 6));
    expect(
      doc.layers[1].vector!.path.subpaths.first.points.first.at,
      const Offset(6, 6),
    );
  });

  testWidgets("the pen draws a path that is made a selection", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("volume.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    // The strip opens whole, so zoom in to place points apart.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip("Zoom in").first);
      await tester.pumpAndSettle();
    }
    final doc = c.bitmapFor("volume.bmp")!;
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
    Offset at(double x, double y) => origin + Offset(x, y) * zoom;
    Future<void> click(double x, double y) async {
      await tester.tapAt(at(x, y), kind: PointerDeviceKind.mouse);
      await tester.pump();
    }

    await tester.tapAt(at(1, 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.pump();
    expect(c.paint.tool, PaintTool.pen);
    await click(4, 4);
    await click(20, 4);
    // A drag makes a curve.
    final drag = await tester.startGesture(
      at(20, 12),
      kind: PointerDeviceKind.mouse,
    );
    await drag.moveTo(at(16, 14));
    await drag.up();
    await tester.pump();
    await click(4, 4);
    final sub = doc.workPath!.subpaths.single;
    expect((sub.closed, sub.points.length), (true, 3));
    expect(sub.points[2].out, isNotNull);
    expect(sub.points[0].out, isNull);
    await tester.tap(find.byTooltip("Make selection"));
    await tester.pumpAndSettle();
    expect(doc.picks.selection!.contains(12, 6), isTrue);
  });

  test("a linked vector mask is transformed with its layer", () {
    for (final linked in [true, false]) {
      final doc = _doc()
        ..workPath = _square(4, 12)
        ..addVectorMask()
        ..setVectorMask(linked: linked);
      doc.leaveVector();
      final moving = PixelTransform.of(
        doc,
        PixelSelection.rect(16, 16, const PixelRect(0, 0, 16, 16)),
        erased: 0,
      )!;
      moving.apply(moving.frame.moved(const Offset(2, 0)));
      final first = doc.layers[1].vector!.path.subpaths.first.points.first;
      expect(first.at, Offset(linked ? 6 : 4, 4), reason: "linked $linked");
    }
  });

  testWidgets("the layer list and the Layer menu work vector masks", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject(), unsaved: true);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c
      ..createFile("art.png", size: (16, 16))
      ..open("art.png");
    await tester.pumpAndSettle();
    final doc = c.bitmapFor("art.png")!
      ..addLayer("Top")
      ..workPath = _square(4, 12);
    c.commit("art.png");
    await tester.pumpAndSettle();
    await pickMenu(tester, "Layer", ["Vector mask", "Add vector mask"]);
    expect(doc.layers[1].vector, isNotNull);
    expect(doc.editingVector, isTrue);
    await tester.tap(find.bySemanticsLabel("Layer pixels").first);
    await tester.pumpAndSettle();
    expect(doc.editingVector, isFalse);
    await tester.tap(find.bySemanticsLabel("Vector mask"));
    await tester.pumpAndSettle();
    expect(doc.editingVector, isTrue);
    expect(find.text("Density %"), findsOneWidget);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tap(find.bySemanticsLabel("Vector mask"));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(doc.layers[1].vector!.enabled, isFalse);
    await pickMenu(tester, "Layer", ["Vector mask", "Delete vector mask"]);
    expect(doc.layers[1].vector, isNull);
  });
}
