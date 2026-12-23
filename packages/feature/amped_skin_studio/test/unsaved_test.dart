import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

SkinStudioController _two() =>
    SkinStudioController(
        SkinProject.blank(SkinKind.modern, "Sample")
          ..files.writeText("scripts/a.m", "// a")
          ..files.writeText("scripts/b.m", "// b"),
      )
      ..open("scripts/a.m")
      ..open("scripts/b.m");

void main() {
  test("saving one file leaves the changes of another unsaved", () {
    final c = _two()
      ..setText("scripts/a.m", "// a changed")
      ..setText("scripts/b.m", "// b changed");
    addTearDown(c.dispose);

    final written = c.snapshotSaving("scripts/a.m").project.files;
    expect(written.readText("scripts/a.m"), "// a changed");
    expect(written.readText("scripts/b.m"), "// b");

    c.markFileSaved("scripts/a.m");
    expect(c.isDirty("scripts/a.m"), isFalse);
    expect(c.isDirty("scripts/b.m"), isTrue);
  });

  test("a file put back is as it was saved, and a new one is gone", () {
    final c = _two()..setText("scripts/a.m", "// a changed");
    addTearDown(c.dispose);
    c.revert("scripts/a.m");
    expect(c.textOf("scripts/a.m"), "// a");
    expect(c.hasUnsavedChanges, isFalse);

    c.createFile("scripts/new.m");
    c.revert("scripts/new.m");
    expect(c.project.files.exists("scripts/new.m"), isFalse);
  });

  testWidgets("closing a changed tab asks, and each answer is kept to", (
    tester,
  ) async {
    final c = _two();
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.pumpAndSettle();

    Future<void> close() async {
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    c.setText("scripts/b.m", "// changed");
    await tester.pumpAndSettle();
    await close();
    expect(find.text("Save changes to b.m?"), findsOneWidget);
    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();
    expect(c.openPaths, contains("scripts/b.m"));

    await close();
    await tester.tap(find.text("Don’t save"));
    await tester.pumpAndSettle();
    expect(c.openPaths, isNot(contains("scripts/b.m")));
    expect(c.textOf("scripts/b.m"), "// b");

    c.setText("scripts/a.m", "// kept");
    await tester.pumpAndSettle();
    await close();
    await tester.tap(find.text("Save").last);
    await tester.pumpAndSettle();
    expect(c.openPaths, isEmpty);
    expect(host.saves, 1);
    expect(c.hasUnsavedChanges, isFalse);
  });
}
