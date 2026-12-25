import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_painter.dart";
import "package:amped_skin_studio/src/graphics/guides.dart";
import "package:amped_skin_studio/src/graphics/layer_art.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const path = "cbuttons.bmp";

void main() {
  late SkinStudioController c;

  Future<Offset Function(double, double)> open(WidgetTester tester) async {
    c = SkinStudioController(SkinProject.blank(SkinKind.classic, "Sample"))
      ..open(path);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final canvas = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is BitmapPainter,
    );
    // A place on the canvas by its pixel, at the 4x it opens at.
    return (double x, double y) =>
        tester.getTopLeft(canvas) + Offset(x * 4, y * 4);
  }

  test("a span lands on a guide from the side it is on", () {
    expect(guideSpan(19.5, 40.5, [20, 40], 2), (20, 39));
    expect(guideSpan(40.5, 19.5, [20, 40], 2), (39, 20));
    expect(guideSpan(5.5, 9.5, [20], 2), (5, 9));
    // A click beside a guide is the one pixel on that side.
    expect(guideSpan(19.5, 19.5, [20], 2), (19, 19));
    expect(guideSpan(20.5, 20.5, [20], 2), (20, 20));
  });

  testWidgets("a guide is dragged out of a ruler and back", (tester) async {
    final at = await open(tester);
    final top = find.byKey(const ValueKey("ruler-top"));
    final left = find.byKey(const ValueKey("ruler-left"));
    await tester.dragFrom(
      tester.getCenter(top),
      at(30, 10) - tester.getCenter(top),
    );
    await tester.pump();
    expect(c.marksOf(path).rows, [10]);
    await tester.dragFrom(
      tester.getCenter(left),
      at(50, 10) - tester.getCenter(left),
    );
    await tester.pump();
    expect(c.marksOf(path).columns, [50]);
    expect(c.isDirty(path), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.pump();
    await tester.dragFrom(at(50, 20), const Offset(8 * 4, 0));
    await tester.pump();
    expect(c.marksOf(path).columns, [58]);
    // Onto the ruler, and it is gone; the file is as it was.
    await tester.dragFrom(at(58, 20), tester.getCenter(left) - at(58, 20));
    await tester.pump();
    await tester.dragFrom(at(20, 10), tester.getCenter(top) - at(20, 10));
    await tester.pump();
    expect(c.marksOf(path), const SkinMarks());
    expect(c.isDirty(path), isFalse);
  });

  testWidgets("drawing snaps to guides while Control is held", (tester) async {
    final at = await open(tester);
    c.setMarks(path, const SkinMarks(columns: [20, 40], rows: [10, 30]));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
    await tester.pump();
    Future<Rect> drawn() async {
      await tester.dragFrom(at(18.5, 8.5), at(41.5, 31.5) - at(18.5, 8.5));
      await tester.pump();
      final art = c.bitmapFor(path)!.art! as ShapeArt;
      return Rect.fromPoints(art.corners[0], art.corners[2]);
    }

    expect(await drawn(), const Rect.fromLTRB(18, 8, 42, 32));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    expect(await drawn(), const Rect.fromLTRB(20, 10, 40, 30));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  });

  testWidgets("rulers and guides can be hidden, and guides cleared", (
    tester,
  ) async {
    await open(tester);
    c.setMarks(path, const SkinMarks(columns: [20]));
    await tester.pump();
    await pickView(tester, "Clear guides");
    expect(c.marksOf(path).columns, isEmpty);
    await pickView(tester, "Rulers");
    expect(find.byKey(const ValueKey("ruler-top")), findsNothing);
  });

  testWidgets("the part map is switched per file", (tester) async {
    await open(tester);
    await pickView(tester, "Part map");
    expect(c.marksOf(path).map, isFalse);
    c.open("main.bmp");
    await tester.pumpAndSettle();
    expect(c.marksOf("main.bmp").map, isTrue);
  });

  test("guides go where their file goes", () {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    );
    addTearDown(c.dispose);
    const marks = SkinMarks(rows: [4]);
    c.setMarks(path, marks);
    expect(c.snapshot().marks, {path: marks});
    c.duplicateFile(path);
    expect(c.marksOf(c.activePath!), marks);
    c.renameFile(path, "buttons.bmp");
    expect(c.marksOf("buttons.bmp"), marks);
    expect(c.marksOf(path), const SkinMarks());
    c.deleteFile("buttons.bmp");
    expect(c.snapshot().marks.containsKey("buttons.bmp"), isFalse);
    c.setMarks("main.bmp", marks);
    c.revert("main.bmp");
    expect(c.marksOf("main.bmp"), const SkinMarks());
  });
}
