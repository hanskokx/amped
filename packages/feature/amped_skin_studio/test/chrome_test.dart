import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/color_picker.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/graphics/window_view.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

SkinStudioController _classic() =>
    SkinStudioController(SkinProject.blank(SkinKind.classic, "Sample"));

void main() {
  testWidgets("the hotspot is dragged, and set where it is let go", (
    tester,
  ) async {
    final c = _classic();
    addTearDown(c.dispose);
    c.createCursor("normal.cur");
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    c.paint.tool = PaintTool.hotspot;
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
    Offset at(int x, int y) => origin + Offset(x * 4 + 2, y * 4 + 2);
    final art = c.cursorFor("normal.cur")!.art;
    final was = (art.hotspotX, art.hotspotY);
    final drag = await tester.startGesture(at(2, 2));
    await drag.moveTo(at(9, 7));
    await tester.pump();
    expect((art.hotspotX, art.hotspotY), was);
    await drag.up();
    await tester.pumpAndSettle();
    final set = c.cursorFor("normal.cur")!.art;
    expect((set.hotspotX, set.hotspotY), (9, 7));
  });

  testWidgets("the preview panel shows the whole window when asked", (
    tester,
  ) async {
    final c = _classic()..open("cbuttons.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    expect(find.byType(ClassicWindowView), findsNothing);
    await tester.tap(find.byTooltip("Show the window"));
    await tester.pumpAndSettle();
    expect(find.byType(ClassicWindowView), findsOneWidget);
  });

  testWidgets("a small color panel scrolls, with nothing cut off", (
    tester,
  ) async {
    final paint = PaintState();
    addTearDown(paint.dispose);
    final c = _classic()..open("volume.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    tester.view.physicalSize = const Size(900, 500);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final picker = tester.getSize(find.byType(ColorPicker));
    expect(picker.height, ColorPicker.minSize.height);
    final top = tester.getTopLeft(find.byType(ColorPicker));
    await tester.dragFrom(top + const Offset(4, 40), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(ColorPicker)).dy, lessThan(top.dy));
    expect(tester.takeException(), isNull);
  });
}
