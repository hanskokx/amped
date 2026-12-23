import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/editor/line_diff.dart";
import "package:amped_skin_studio/src/editor/minimap.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

void main() {
  test("lines added and removed are told from those kept", () {
    expect(lineDiff("a\nb\nc\nd", "a\nc\nx\nd"), [
      (DiffKind.same, "a"),
      (DiffKind.removed, "b"),
      (DiffKind.same, "c"),
      (DiffKind.added, "x"),
      (DiffKind.same, "d"),
    ]);
    expect(lineDiff("a", "a"), [(DiffKind.same, "a")]);
    expect(lineDiff("a", "b"), [
      (DiffKind.removed, "a"),
      (DiffKind.added, "b"),
    ]);
  });

  testWidgets("a long script has a minimap, and is compared with the saved", (
    tester,
  ) async {
    final long = [for (var i = 0; i < 300; i++) "  // line $i", ""].join("\n");
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.modern, "Sample")
        ..files.writeText("scripts/a.m", long),
    )..open("scripts/a.m");
    addTearDown(c.dispose);
    c.markSaved();
    c.setText("scripts/a.m", "// new\n$long");
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();

    expect(find.byType(Minimap), findsOneWidget);
    final scroll = tester.widget<Minimap>(find.byType(Minimap)).scroll;
    await tester.tapAt(tester.getCenter(find.byType(Minimap)));
    await tester.pump();
    expect(scroll.offset, greaterThan(0));
    await tester.drag(find.byType(Minimap), const Offset(0, -200));
    await tester.pump();

    await tester.tapAt(
      tester.getTopRight(find.byType(Minimap)) + const Offset(-100, 20),
    );
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, "Compare");
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text("+ // new"), findsOneWidget);
    await tester.tap(find.text("Close").last);
    await tester.pumpAndSettle();
    expect(find.text("+ // new"), findsNothing);
  });
}
