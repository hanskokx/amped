import "package:amped_cursor/amped_cursor.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

CursorDocument _animated(int frames) => CursorDocument.decode(
  "a.ani",
  writeAni(
    AnimatedCursor.uniform([
      for (var i = 0; i < frames; i++)
        CursorFrame.single(CursorImage.blank(8, 8)),
    ]),
  ),
)!;

void main() {
  test("frames are moved, reversed, sent back and timed together", () {
    final doc = _animated(3);
    final arts = [for (var i = 0; i < 3; i++) doc.artAt(i)];
    doc.moveTo(0, 2);
    expect(
      [for (var i = 0; i < 3; i++) doc.artAt(i)],
      [
        arts[1],
        arts[2],
        arts[0],
      ],
    );
    expect(doc.selected, 2);
    doc.moveTo(0, 5);
    doc.reverse();
    expect(doc.artAt(0), arts[0]);
    expect(doc.selected, 0);
    doc.pingPong();
    expect(doc.length, 4);
    expect(doc.artAt(3), doc.artAt(1));
    doc.setJiffies(9);
    doc.timeAll();
    expect({for (var i = 0; i < 4; i++) doc.jiffiesAt(i)}, {9});
    doc.timeAll();
    doc.undo();
    expect(doc.jiffiesAt(1), isNot(9));

    final two = _animated(2);
    expect(two.canPingPong, isFalse);
    two.pingPong();
    expect(two.length, 2);
  });

  testWidgets("an animated cursor plays and is stepped through", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.modern, "Sample")
        ..files.write("cursors/a.ani", CursorDocument.blankBytes("a.ani")),
    )..open("cursors/a.ani");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final doc = c.cursorFor("cursors/a.ani")!;

    Future<void> press(String tooltip) async {
      await tester.ensureVisible(find.byTooltip(tooltip));
      await tester.pump();
      await tester.tap(find.byTooltip(tooltip));
      await tester.pump();
    }

    await press("Duplicate frame");
    await press("Duplicate frame");
    await press("Previous frame");
    await press("Next frame");
    expect(doc.selected, 2);
    await press("Play");
    await tester.pump(const Duration(milliseconds: 110));
    expect(doc.selected, 0);
    await tester.pump(const Duration(milliseconds: 110));
    expect(doc.selected, 1);
    await press("Pause");
    await tester.pump(const Duration(milliseconds: 500));
    expect(doc.selected, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.period);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.comma);
    await tester.pump();
    await press("Onion skin");
    expect(find.textContaining("Frames before"), findsOneWidget);
    await press("Reverse frames");
    await press("Play forward, then back");
    expect(doc.length, 4);
    await press("Give every frame this time");
  });
}
