import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/graphics/sprite_label.dart";
import "package:amped_skin_studio/src/graphics/tool_icon.dart";
import "package:amped_skin_studio/src/graphics/window_state.dart";
import "package:amped_skin_studio/src/graphics/window_view.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

SkinStudioController _classic() =>
    SkinStudioController(SkinProject.blank(SkinKind.classic, "Sample"));

Finder get _canvas => find
    .descendant(
      of: find.byType(BitmapEditor),
      matching: find.byWidgetPredicate(
        (w) => w is Listener && w.child is CustomPaint,
      ),
    )
    .first;

void main() {
  testWidgets("a mouse's wheel and a pinch zoom the picture", (tester) async {
    final c = _classic()..open("cbuttons.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final width = tester.getSize(_canvas).width;
    final wheel = TestPointer(1, PointerDeviceKind.mouse);
    final at = tester.getCenter(_canvas);
    await tester.sendEventToBinding(wheel.hover(at));
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, -20)));
    await tester.pumpAndSettle();
    expect(tester.getSize(_canvas).width, width / 4 * 5);
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, 20)));
    await tester.pumpAndSettle();
    expect(tester.getSize(_canvas).width, width);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, -20)));
    await tester.pumpAndSettle();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(tester.getSize(_canvas).width, width);

    final pad = TestPointer(2, PointerDeviceKind.trackpad);
    await tester.sendEventToBinding(pad.panZoomStart(at));
    await tester.sendEventToBinding(pad.panZoomUpdate(at, scale: 2));
    await tester.pump();
    await tester.sendEventToBinding(pad.panZoomEnd());
    await tester.pumpAndSettle();
    expect(tester.getSize(_canvas).width, width * 2);
    await tester.sendEventToBinding(pad.hover(tester.getCenter(_canvas)));
    await tester.sendEventToBinding(pad.scale(0.5));
    await tester.pumpAndSettle();
    expect(tester.getSize(_canvas).width, width / 4 * 7);
  });

  testWidgets("the pointer on a picture shows its tool", (tester) async {
    final c = _classic()..open("cbuttons.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(_canvas));
    Finder badge(IconData icon) => find.byWidgetPredicate(
      (w) => w is Icon && w.icon == icon && w.size == 14,
    );
    for (final (tool, icon) in [
      (PaintTool.fill, Icons.format_color_fill),
      (PaintTool.picker, Icons.colorize),
      (PaintTool.pencil, Icons.edit),
    ]) {
      c.paint.tool = tool;
      await tester.pump();
      await mouse.moveBy(const Offset(1, 1));
      await tester.pump();
      expect(badge(icon), findsOneWidget);
    }
    // The eraser is drawn, the icon font having none.
    c.paint.tool = PaintTool.eraser;
    await tester.pump();
    expect(
      find.byWidgetPredicate((w) => w is ToolIcon && w.shadow),
      findsOneWidget,
    );
    c.paint.tool = PaintTool.select;
    await tester.pump();
    expect(badge(Icons.edit), findsNothing);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
  });

  testWidgets("a sprite of the preview is named and takes the skin's cursor", (
    tester,
  ) async {
    final c = _classic()..createCursor("normal.cur");
    c.open("main.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Show the window"));
    await tester.pumpAndSettle();
    final view = find.byType(ClassicWindowView);
    final window = find.descendant(
      of: view,
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.size == const Size(550, 232),
      ),
    );
    final origin = tester.getTopLeft(window);
    Offset at(int x, int y) => origin + Offset(x * 2 + 1, y * 2 + 1);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: at(2, 60));
    await mouse.moveTo(at(3, 60));
    await tester.pumpAndSettle();
    expect(find.text("Main · background"), findsOneWidget);
    Iterable<MouseCursor> cursors() => tester
        .widgetList<MouseRegion>(
          find.descendant(of: view, matching: find.byType(MouseRegion)),
        )
        .map((r) => r.cursor);
    expect(cursors(), contains(SystemMouseCursors.none));
    // The skin has no cursor for the title bar.
    await mouse.moveTo(at(100, 6));
    await tester.pumpAndSettle();
    expect(cursors(), isNot(contains(SystemMouseCursors.none)));
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(find.text("Main · background"), findsNothing);
  });

  test("a window's areas have the player's cursors", () {
    String main(int x, int y) => cursorAt(ClassicWindow.main, x, y);
    expect(main(7, 4), "mainmenu");
    expect(main(245, 4), "min");
    expect(main(255, 4), "winbut");
    expect(main(265, 4), "close");
    expect(main(100, 4), "titlebar");
    expect(main(120, 26), "songname");
    expect(main(20, 75), "posbar");
    expect(main(110, 60), "volbal");
    expect(main(5, 100), "normal");
    String eq(int x, int y) => cursorAt(ClassicWindow.eq, x, y);
    expect(eq(265, 4), "eqclose");
    expect(eq(5, 4), "eqtitle");
    expect(eq(25, 50), "eqslid");
    expect(eq(5, 110), "eqnormal");
    String list(int x, int y) => cursorAt(ClassicWindow.playlist, x, y);
    expect(list(265, 4), "pclose");
    expect(list(255, 4), "pwinbut");
    expect(list(5, 4), "ptbar");
    expect(list(260, 100), "pvscroll");
    expect(list(260, 220), "psize");
    expect(list(5, 100), "pnormal");
    expect(spriteLabel("titlebar.clutter"), "Titlebar · clutter");
    expect(spriteLabel("a skin's own"), "a skin's own");
  });
}
