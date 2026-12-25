import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_painter.dart";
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
    return (double x, double y) =>
        tester.getTopLeft(canvas) + Offset(x * 4, y * 4);
  }

  test("a resized canvas keeps the picture where it is pinned", () {
    final doc = BitmapDocument.filled(4, 3, 0, isPng: true)
      ..beginStep()
      ..setPixel(0, 0, 0xFFFF0000)
      ..resizeCanvas(8, 6, dx: 4, dy: 3, fill: 0xFF000000);
    expect((doc.width, doc.height), (8, 6));
    expect(doc.pixel(4, 3), 0xFFFF0000);
    expect(doc.pixel(0, 0), 0);
    doc.undo();
    expect((doc.width, doc.height, doc.pixel(0, 0)), (4, 3, 0xFFFF0000));
    doc
      ..redo()
      ..resizeCanvas(2, 2, dx: -4, dy: -3, fill: 0xFF000000);
    expect(doc.pixel(0, 0), 0xFFFF0000);
  });

  test("what a bitmap without transparency gains is filled", () {
    final doc = BitmapDocument.filled(2, 2, 0xFF0000FF)
      ..resizeCanvas(3, 2, dx: 0, dy: 0, fill: 0xFF00FF00);
    expect(doc.pixel(2, 0), 0xFF00FF00);
    expect(doc.pixel(1, 1), 0xFF0000FF);
  });

  testWidgets("the canvas is resized, and its guides go with it", (
    tester,
  ) async {
    await open(tester);
    c.setMarks(path, const SkinMarks(columns: [10], rows: [5]));
    await tester.pump();
    await tester.tap(find.byTooltip("Canvas size"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey("canvas-width")), "146");
    await tester.enterText(find.byKey(const ValueKey("canvas-height")), "46");
    await tester.tap(find.byTooltip("Pin Bottom right"));
    await tester.tap(find.text("Apply"));
    await tester.pumpAndSettle();
    final doc = c.bitmapFor(path)!;
    expect((doc.width, doc.height), (146, 46));
    expect(c.marksOf(path), const SkinMarks(columns: [20], rows: [15]));
    expect(c.isDirty(path), isTrue);
    await tester.tap(find.byTooltip("Undo"));
    await tester.pumpAndSettle();
    expect((doc.width, doc.height), (136, 36));
    expect(c.marksOf(path), const SkinMarks(columns: [10], rows: [5]));
  });

  test("a new picture is one that can be drawn on", () {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.modern, "Sample"),
    );
    addTearDown(c.dispose);
    c.createFile("knob.png", size: (12, 7));
    final doc = c.bitmapFor("knob.png")!;
    expect((doc.width, doc.height, doc.pixel(0, 0)), (12, 7, 0));
  });

  testWidgets("Shift and a click draw a line from the last point", (
    tester,
  ) async {
    final at = await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    final color = c.paint.color;
    await tester.tapAt(at(5.5, 5.5));
    await tester.pump();
    expect(c.bitmapFor(path)!.pixel(10, 5), isNot(color));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tapAt(at(15.5, 5.5));
    await tester.tapAt(at(15.5, 15.5));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(c.bitmapFor(path)!.pixel(10, 5), color);
    expect(c.bitmapFor(path)!.pixel(15, 10), color);
  });

  testWidgets("with snapping on, no key is needed", (tester) async {
    final at = await open(tester);
    c.setMarks(path, const SkinMarks(columns: [20]));
    await pickView(tester, "Snap to guides");
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    await tester.tapAt(at(18.5, 5.5));
    await tester.pump();
    expect(c.bitmapFor(path)!.pixel(19, 5), c.paint.color);
    expect(c.bitmapFor(path)!.pixel(18, 5), isNot(c.paint.color));
  });
}
