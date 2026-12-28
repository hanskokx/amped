import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/drawing_surface.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

SkinStudioController _classic() =>
    SkinStudioController(SkinProject.blank(SkinKind.classic, "Sample"));

void main() {
  testWidgets("a second pointer does not drag the stroke about", (
    tester,
  ) async {
    final c = _classic()..open("main.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    // Room to open at four times the size.
    tester.view.physicalSize = const Size(2600, 1400);
    await tester.pumpAndSettle();
    final doc = c.bitmapFor("main.bmp")!;
    c.paint.color = 0xFFFF00FF;
    final canvas = find
        .descendant(
          of: find.byType(BitmapEditor),
          matching: find.byWidgetPredicate(
            (w) => w is Listener && w.child is CustomPaint,
          ),
        )
        .first;
    final origin = tester.getTopLeft(canvas);
    Offset at(int x, int y) => origin + Offset(x * 4 + 2, y * 4 + 2);
    // Two fingers: a second device pressing while the first draws.
    final first = TestPointer(1, PointerDeviceKind.touch, 1);
    final second = TestPointer(2, PointerDeviceKind.touch, 2);
    await tester.sendEventToBinding(first.down(at(2, 2)));
    await tester.sendEventToBinding(second.down(at(2, 40)));
    for (var x = 3; x < 20; x++) {
      await tester.sendEventToBinding(first.move(at(x, 2)));
      await tester.sendEventToBinding(second.move(at(2, 40)));
    }
    await tester.sendEventToBinding(second.up());
    await tester.sendEventToBinding(first.up());
    await tester.pumpAndSettle();
    final drawn = [
      for (var y = 0; y < doc.height; y++)
        for (var x = 0; x < doc.width; x++)
          if (doc.pixel(x, y) == 0xFFFF00FF) y,
    ];
    expect(drawn, everyElement(2));
    expect(drawn, hasLength(18));
  });

  testWidgets("a short window scrolls the editor, and keeps its tools", (
    tester,
  ) async {
    final c = _classic();
    addTearDown(c.dispose);
    c.createCursor("normal.cur");
    c.animateCursor("normal.cur");
    await pumpStudio(tester, c, FakeHost());
    tester.view.physicalSize = const Size(900, 540);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    c.browse("main.bmp");
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final tools = find.byKey(
      const ValueKey("dockable_toolbar_positioned_tools"),
    );
    expect(tester.getSize(tools).height, greaterThan(200));
    expect(
      tester.getSize(find.byType(DrawingSurface)).height,
      lessThan(DrawingSurface.minSize.height),
    );
  });
}
