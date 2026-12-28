import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/graphics/selection.dart";
import "package:amped_skin_studio/src/graphics/selection_painter.dart";
import "package:amped_skin_studio/src/graphics/tool_pointer.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _red = 0xFFFF0000;
const int _white = 0xFFFFFFFF;

BitmapDocument _blank() => BitmapDocument.filled(20, 20, _white);

int _count(BitmapDocument doc, int color) {
  var count = 0;
  for (var y = 0; y < doc.height; y++) {
    for (var x = 0; x < doc.width; x++) {
      if (doc.pixel(x, y) == color) count++;
    }
  }
  return count;
}

Finder get _canvas => find
    .descendant(
      of: find.byType(BitmapEditor),
      matching: find.byWidgetPredicate(
        (w) => w is Listener && w.child is CustomPaint,
      ),
    )
    .first;

void main() {
  test("a selection's outline is one closed walk around each part", () {
    final box = PixelSelection.rect(8, 8, const PixelRect(1, 2, 3, 2));
    expect(selectionOutlines(box), [
      const [Offset(1, 2), Offset(4, 2), Offset(4, 4), Offset(1, 4)],
    ]);
    final two = box.combine(
      PixelSelection.rect(8, 8, const PixelRect(5, 5, 2, 2)),
      remove: false,
    )!;
    expect(selectionOutlines(two), hasLength(2));
  });

  test("the brush has a size and a shape, and outlines a width", () {
    final square = _blank()..stamp(10, 10, _red, size: 4);
    expect(_count(square, _red), 16);
    final round = _blank()..stamp(10, 10, _red, size: 5, round: true);
    expect(_count(round, _red), inExclusiveRange(12, 25));
    final line = _blank()..line(2, 2, 9, 2, _red, size: 2);
    expect(_count(line, _red), 18);
    final outline = _blank()
      ..shape(ShapeKind.rectangle, 0, 0, 9, 9, _red, width: 2);
    expect(_count(outline, _red), 64);
  });

  test("a fill takes near colors, joined or everywhere", () {
    BitmapDocument striped() => _blank()
      ..setPixel(1, 0, 0xFFF0F0F0)
      ..line(2, 0, 2, 19, _red);
    final exact = striped()..fill(0, 0, 0xFF000000);
    expect(_count(exact, 0xFF000000), 39);
    final near = striped()..fill(0, 0, 0xFF000000, tolerance: 16);
    expect(_count(near, 0xFF000000), 40);
    final everywhere = striped()
      ..fill(0, 0, 0xFF000000, tolerance: 16, contiguous: false);
    expect(_count(everywhere, 0xFF000000), 380);
  });

  test("selections are of any shape, and add and take away", () {
    final box = PixelSelection.rect(20, 20, const PixelRect(0, 0, 10, 10));
    final oval = PixelSelection.ellipse(20, 20, const PixelRect(0, 0, 10, 10));
    expect(oval.contains(5, 5), isTrue);
    expect(oval.contains(0, 0), isFalse);
    expect(oval.bounds, box.bounds);
    final lasso = PixelSelection.lasso(20, 20, [(0, 0), (8, 0), (0, 8)]);
    expect(lasso.contains(2, 2), isTrue);
    expect(lasso.contains(7, 7), isFalse);
    expect(box.combine(box, remove: true), isNull);
    final other = PixelSelection.rect(20, 20, const PixelRect(15, 15, 2, 2));
    expect(box.combine(other)!.bounds, const PixelRect(0, 0, 17, 17));

    final doc = _blank()..fill(0, 0, _red);
    final patch = doc.copy(oval.bounds!, coverage: oval.coverage)!;
    final onto = _blank()..paste(patch, 0, 0);
    expect(onto.pixel(0, 0), _white);
    expect(onto.pixel(5, 5), _red);
  });

  testWidgets("selections are feathered and intersected", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("volume.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final origin = tester.getTopLeft(_canvas);
    final zoom =
        tester.getSize(_canvas).width / c.bitmapFor("volume.bmp")!.width;
    Offset at(int x, int y) => origin + Offset(x + 0.5, y + 0.5) * zoom;
    PixelSelection picked() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.foregroundPainter)
        .whereType<SelectionPainter>()
        .first
        .selection!;
    Future<void> drag((int, int) from, (int, int) to) async {
      final gesture = await tester.startGesture(
        at(from.$1, from.$2),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveTo(at(to.$1, to.$2));
      await gesture.up();
      await tester.pump();
    }

    c.paint.tool = PaintTool.select;
    await tester.pump();
    await drag((2, 2), (11, 9));
    expect(picked().coverage(2, 5), 255);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await drag((6, 2), (20, 9));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(picked().bounds, const PixelRect(6, 2, 6, 8));

    await pickMenu(tester, "Select", ["Feather..."]);
    await tester.tap(find.text("Apply"));
    await tester.pumpAndSettle();
    expect(picked().coverage(6, 5), inExclusiveRange(0, 255));

    c.paint.feather = 2;
    await tester.pump();
    await drag((2, 2), (11, 9));
    expect(picked().coverage(2, 5), inExclusiveRange(0, 255));
  });

  testWidgets("the selection tools pick, and Delete clears what they pick", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("volume.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final doc = c.bitmapFor("volume.bmp")!;
    final origin = tester.getTopLeft(_canvas);

    // Held, dragged to a tool of the flyout and let go over it.
    final held = await tester.startGesture(
      tester.getCenter(toolButton("Select")),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await held.moveTo(
      tester.getCenter(find.text("Elliptical selection")),
    );
    await tester.pump();
    await held.up();
    await tester.pumpAndSettle();
    expect(c.paint.tool, PaintTool.selectEllipse);
    expect(toolButton("Elliptical selection"), findsOneWidget);
    // Photoshop's keys pick tools, and Shift the next of a group.
    await tester.tapAt(origin + const Offset(2, 2));
    await tester.pump();
    for (final (key, tool) in [
      (LogicalKeyboardKey.keyB, PaintTool.pencil),
      (LogicalKeyboardKey.keyV, PaintTool.move),
      (LogicalKeyboardKey.keyM, PaintTool.selectEllipse),
      (LogicalKeyboardKey.keyL, PaintTool.lasso),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
      expect(c.paint.tool, tool);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(c.paint.tool, PaintTool.fill);
    c.paint.tool = PaintTool.lasso;
    await tester.pump();

    await tester.dragFrom(origin + const Offset(2, 2), const Offset(40, 0));
    await tester.pump(const Duration(seconds: 1));
    c.paint.color = _red;
    for (final tool in [
      PaintTool.select,
      PaintTool.selectEllipse,
      PaintTool.wand,
    ]) {
      c.paint.tool = tool;
      await tester.pump();
      await tester.dragFrom(origin + const Offset(2, 2), const Offset(30, 20));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.dragFrom(origin + const Offset(60, 2), const Offset(30, 20));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    expect(c.isDirty("volume.bmp"), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // The brush keys, and the options of the tool in hand.
    c.paint.tool = PaintTool.pencil;
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);
    expect(c.paint.brushSize, 2);
    await tester.pump();
    await tester.tap(find.byTooltip("Larger brush"));
    await tester.pump();
    await tester.tap(find.byTooltip("Smaller brush"));
    await tester.tap(find.byTooltip("Round brush"));
    await tester.pump();
    expect((c.paint.brushSize, c.paint.brushRound), (2, true));
    // Shift and the bracket keys soften and harden it, and the outline shows
    // the faded part.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect((c.paint.brushSize, c.paint.brushHardness), (2, 75));
    await tester.pump();
    await tester.tap(find.byTooltip("Softer brush"));
    await tester.pump();
    await tester.tap(find.byTooltip("Harder brush"));
    await tester.pump();
    await tester.tap(find.byTooltip("Softer brush"));
    await tester.pump();
    expect(c.paint.brushHardness, 50);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(origin + const Offset(20, 20));
    await tester.pump();
    expect(
      tester.widget<BrushOutline>(find.byType(BrushOutline)).hardness,
      0.5,
    );
    await mouse.removePointer();
    await tester.pump();
    c.paint.brushHardness = 100;
    await tester.pump();
    await tester.tapAt(origin + const Offset(20, 20));
    await tester.pump();
    expect(_count(doc, _red), greaterThan(1));

    c.paint.tool = PaintTool.fill;
    await tester.pump();
    await tester.tap(find.byTooltip("More tolerance"));
    await tester.pump();
    await tester.tap(find.byTooltip("More tolerance"));
    await tester.pump();
    await tester.tap(find.byTooltip("Less tolerance"));
    await tester.tap(find.byTooltip("Joined pixels only"));
    expect((c.paint.tolerance, c.paint.contiguous), (8, false));

    // The shapes are pictures, picked from the flyout.
    await tester.tap(toolButton("Rectangle"), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text("Ellipse"), findsNothing);
    await tester.tap(find.bySemanticsLabel("Ellipse").last);
    await tester.pumpAndSettle();
    expect(c.paint.shape, ShapeKind.ellipse);

    // A press beside the flyout, or Escape, closes it and picks nothing.
    for (final close in [
      () => tester.tapAt(origin + const Offset(200, 10)),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
    ]) {
      await tester.tap(toolButton("Ellipse"), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel("Triangle"), findsOneWidget);
      await close();
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel("Triangle"), findsNothing);
    }
    expect(c.paint.shape, ShapeKind.ellipse);
  });
}
