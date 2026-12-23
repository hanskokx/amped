import "dart:math";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/layer_art.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _black = 0xFF000000;
const int _red = 0xFFFF0000;
const int _white = 0xFFFFFFFF;

Finder get _canvas => find
    .descendant(
      of: find.byType(BitmapEditor),
      matching: find.byWidgetPredicate(
        (w) => w is Listener && w.child is CustomPaint,
      ),
    )
    .first;

void main() {
  test("a shape keeps its outline, fill and corners as it is changed", () {
    final shape = ShapeArt.box(
      ShapeKind.rectangle,
      const Rect.fromLTWH(2, 2, 10, 10),
      stroke: _red,
      fill: _white,
    );
    int at(ShapeArt art, int x, int y) => art.render(20, 20)[y * 20 + x];
    expect(at(shape, 2, 2), _red);
    expect(at(shape, 5, 5), _white);
    expect(at(shape, 15, 15), 0);
    expect(at(shape.moved(const Offset(5, 5)), 7, 7), _red);
    expect(
      shape.stretched(2, const Offset(18, 18)).bounds,
      const Rect.fromLTWH(2, 2, 16, 16),
    );
    final bent = shape.withPoint(2, const Offset(18, 18));
    expect(bent.points[2], const Offset(18, 18));
    expect(bent.points[1], shape.points[1]);
    final rounded = shape.copyWith(radii: [4, 0, 0, 0]);
    expect(at(rounded, 2, 2), 0);
    expect(at(rounded, 11, 2), _red);
    final oval = ShapeArt.box(
      ShapeKind.ellipse,
      const Rect.fromLTWH(0, 0, 10, 10),
      stroke: _red,
    );
    expect(oval.withPoint(2, const Offset(16, 16)).bounds.width, 16);
    expect(oval.roundable, isFalse);
  });

  test("a gradient runs along its line or in circles", () {
    const line = GradientArt(
      from: Offset(0.5, 0.5),
      to: Offset(10.5, 0.5),
      start: _black,
      end: _white,
    );
    final pixels = line.render(11, 11);
    expect(pixels[0], _black);
    expect(pixels[5], 0xFF808080);
    expect(pixels[10], _white);
    expect(line.copyWith(radial: true).render(11, 11)[5 * 11], 0xFF808080);
    expect(
      line.copyWith(end: 0).render(11, 11)[5],
      0x80000000,
      reason: "a run into transparent keeps its color",
    );
  });

  test("art is a layer of its own, undone as one step", () {
    final doc = BitmapDocument.filled(20, 20, _white)
      ..addArt(
        ShapeArt.box(
          ShapeKind.rectangle,
          const Rect.fromLTWH(2, 2, 6, 6),
          stroke: _red,
        ),
      );
    expect(doc.layers, hasLength(2));
    expect(doc.artAt(2, 2), 1);
    expect(doc.artAt(15, 15), isNull);
    doc
      ..beginArtStep()
      ..setArt(doc.art!.moved(const Offset(10, 10)));
    expect(doc.pixel(12, 12), _red);
    expect(doc.pixel(2, 2), _white);
    doc.undo();
    expect(doc.pixel(2, 2), _red);
    // Drawn on, it is plain pixels.
    doc
      ..beginStep()
      ..setPixel(0, 0, _red);
    expect(doc.art, isNull);
  });

  testWidgets("shapes and gradients are drawn, then moved and changed", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("main.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final doc = c.bitmapFor("main.bmp")!;
    final origin = tester.getTopLeft(_canvas);
    final zoom = tester.getSize(_canvas).width / doc.width;
    // The place of a pixel's middle, and of a point of the picture.
    Offset pixel(int x, int y) => origin + Offset(x + 0.5, y + 0.5) * zoom;
    Offset point(double x, double y) => origin + Offset(x, y) * zoom;
    Future<void> drag(Offset from, Offset to) async {
      final gesture = await tester.startGesture(from);
      await gesture.moveTo(to);
      await gesture.up();
      await tester.pump();
    }

    c.paint
      ..background = 0xFF00FF00
      ..filled = true
      ..shape = ShapeKind.rectangle
      ..color = _red;
    await tester.pump();
    final layers = doc.layers.length;
    await drag(pixel(10, 10), pixel(20, 20));
    expect(doc.layers, hasLength(layers + 1));
    expect(doc.pixel(10, 10), _red);
    expect(doc.pixel(15, 15), 0xFF00FF00, reason: "filled in the background");

    // Alt draws out from the middle.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await drag(pixel(40, 40), pixel(44, 44));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect((doc.art! as ShapeArt).bounds, const Rect.fromLTRB(36, 36, 45, 45));

    // The move tool picks the first shape and moves it, then resizes it.
    c.paint.tool = PaintTool.move;
    await tester.pumpAndSettle();
    await drag(pixel(15, 15), pixel(17, 15));
    expect((doc.art! as ShapeArt).bounds.left, 12);
    final box = (doc.art! as ShapeArt).bounds;
    await drag(
      point(box.right, box.bottom),
      point(box.right + 4, box.bottom + 4),
    );
    expect((doc.art! as ShapeArt).bounds.width, box.width + 4);
    // A color chosen while it is picked is given to it.
    c.paint.color = 0xFF0000FF;
    await tester.pump();
    c.paint.background = 0xFF00FFFF;
    await tester.pump();
    c.paint.brushSize = 2;
    await tester.pump();
    final styled = doc.art! as ShapeArt;
    expect(
      (styled.stroke, styled.fill, styled.width),
      (0xFF0000FF, 0xFF00FFFF, 2),
    );
    await tester.tap(find.byTooltip("Filled"));
    await tester.pump();
    expect((doc.art! as ShapeArt).fill, 0);
    await tester.tap(find.byTooltip("Rounder corners"));
    await tester.pump();
    expect((doc.art! as ShapeArt).radii, everyElement(1));

    // The knob above the box turns the shape about its middle; Shift keeps to
    // steps of 15 degrees.
    var turning = doc.art! as ShapeArt;
    final middle = point(turning.center.dx, turning.center.dy);
    final [topLeft, topRight, ...] = turning.corners;
    final top = (topLeft + topRight) / 2;
    final knob = point(top.dx, top.dy) - const Offset(0, 20);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await drag(knob, middle + Offset(middle.dy - knob.dy, 0));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    turning = doc.art! as ShapeArt;
    expect(turning.angle, closeTo(pi / 2, 1e-9));
    doc.undo();
    expect((doc.art! as ShapeArt).angle, 0);

    // The direct tool moves one corner and rounds it alone.
    c.paint.tool = PaintTool.direct;
    await tester.pumpAndSettle();
    final corner = (doc.art! as ShapeArt).points[2];
    await drag(
      point(corner.dx, corner.dy),
      point(corner.dx + 5, corner.dy + 3),
    );
    final bent = doc.art! as ShapeArt;
    expect(bent.points[2], corner + const Offset(5, 3));
    expect(bent.points[0], Offset(box.left, box.top));
    await tester.tap(find.byTooltip("Rounder corners"));
    await tester.pump();
    expect((doc.art! as ShapeArt).radii, [1, 1, 2, 1]);
    await tester.tap(find.byTooltip("Sharper corners"));
    await tester.pump();

    // A pencil draws on a layer of its own, leaving the shape be.
    c.paint.tool = PaintTool.pencil;
    await tester.pumpAndSettle();
    final before = doc.layers.length;
    await tester.tapAt(pixel(2, 2));
    await tester.pump();
    expect(doc.layers, hasLength(before + 1));

    // A gradient, then its end dragged and made radial.
    c.paint.tool = PaintTool.gradient;
    await tester.pumpAndSettle();
    await drag(pixel(0, 0), pixel(30, 0));
    var gradient = doc.art! as GradientArt;
    expect(gradient.to, const Offset(30.5, 0.5));
    await drag(point(30.5, 0.5), point(50.5, 0.5));
    gradient = doc.art! as GradientArt;
    expect(gradient.to, const Offset(50.5, 0.5));
    await tester.tap(find.byTooltip("Radial gradient"));
    await tester.pump();
    c.paint.color = _red;
    await tester.pump();
    gradient = doc.art! as GradientArt;
    expect((gradient.radial, gradient.start), (true, _red));

    c.paint.tool = PaintTool.move;
    await tester.pumpAndSettle();
    final count = doc.layers.length;
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    expect(doc.layers, hasLength(count - 1));
  });
}
