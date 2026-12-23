import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/drawing_surface.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _red = 0xFFFF0000;

void main() {
  testWidgets("picked pixels are moved, stretched, put back and cut", (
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
    final ground = doc.pixel(30, 20);
    doc
      ..beginStep()
      ..setPixel(2, 2, _red)
      ..setPixel(3, 2, _red);
    c.commit("cbuttons.bmp");
    await tester.pumpAndSettle();

    Future<void> command(LogicalKeyboardKey key, {bool shift = false}) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
    }

    Future<void> drag(Offset from, Offset to) async {
      final held = await tester.startGesture(from);
      await held.moveTo(to);
      await held.up();
      await tester.pump();
    }

    c.paint.tool = PaintTool.select;
    await tester.pump();
    await drag(at(2, 2), at(3, 2));
    // The move tool takes what is picked along.
    c.paint.tool = PaintTool.move;
    await tester.pump();
    await drag(at(2, 2), at(12, 7));
    expect(doc.pixel(12, 7), _red);
    expect(doc.pixel(13, 7), _red);
    expect(doc.pixel(2, 2), isNot(_red));
    await command(LogicalKeyboardKey.keyZ);
    expect(doc.pixel(2, 2), _red);
    expect(doc.pixel(12, 7), ground);

    // Free transform: a corner stretches, Escape puts back.
    c.paint.tool = PaintTool.select;
    await tester.pump();
    await drag(at(2, 2), at(3, 2));
    await command(LogicalKeyboardKey.keyT);
    const z = Offset(4, 4);
    final origin = tester.getTopLeft(canvas);
    await drag(
      origin + Offset(4 * z.dx, 3 * z.dy),
      origin + Offset(8 * z.dx, 5 * z.dy),
    );
    expect(doc.pixel(7, 4), _red);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(doc.pixel(7, 4), ground);
    expect(doc.pixel(3, 2), _red);

    // Enter keeps what the transform did.
    await command(LogicalKeyboardKey.keyT);
    await drag(at(2, 2), at(2, 12));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(doc.pixel(2, 12), _red);

    // Everything, the rest of it, nothing, and cut.
    await command(LogicalKeyboardKey.keyA);
    await command(LogicalKeyboardKey.keyI, shift: true);
    await command(LogicalKeyboardKey.keyD);
    await command(LogicalKeyboardKey.keyX);
    expect(doc.pixel(2, 12), _red);
    await command(LogicalKeyboardKey.keyA);
    await command(LogicalKeyboardKey.keyX);
    expect(doc.pixel(2, 12), isNot(_red));
    expect(c.clipboard, isNotNull);

    // With Space held, a drag moves the view and draws nothing.
    c.paint.tool = PaintTool.pencil;
    c.paint.color = _red;
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await drag(at(20, 20), at(30, 20));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    expect(doc.pixel(20, 20), isNot(_red));
    expect(find.byType(DrawingSurface), findsOneWidget);

    // Ctrl with J, E and Shift E: a layer copied, joined down, all flattened.
    await command(LogicalKeyboardKey.keyJ);
    await command(LogicalKeyboardKey.keyJ);
    expect(doc.layers, hasLength(3));
    await command(LogicalKeyboardKey.keyE);
    expect(doc.layers, hasLength(2));
    await command(LogicalKeyboardKey.keyE, shift: true);
    expect(doc.layers, hasLength(1));
  });
}
