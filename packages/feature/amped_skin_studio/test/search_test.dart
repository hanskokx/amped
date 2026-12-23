import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const String _a = """
Global int count;

System.onScriptLoaded() {
  count = 1;
}""";

void main() {
  SkinStudioController make() => SkinStudioController(
    SkinProject.blank(SkinKind.modern, "Sample")
      ..files.writeText("scripts/a.m", _a)
      ..files.writeText("notes.txt", "Count the count"),
  );

  test("text is found and replaced across the files", () {
    final c = make();
    addTearDown(c.dispose);
    final found = c.search("count");
    expect(found.where((f) => f.path == "scripts/a.m"), hasLength(2));
    expect(found.where((f) => f.path == "notes.txt"), hasLength(2));
    expect(
      c.search("Count", matchCase: true).map((f) => f.path),
      ["notes.txt"],
    );
    expect(c.search(""), isEmpty);
    c.replaceInFiles("count", "total", false);
    expect(c.textOf("notes.txt"), "total the total");
    expect(c.textOf("scripts/a.m"), contains("Global int total;"));
  });

  test("a name is renamed where it is used, and only there", () {
    final c = make();
    addTearDown(c.dispose);
    final offset = _a.indexOf("count = 1");
    expect(c.renameable("scripts/a.m", offset), "count");
    expect(c.rename("scripts/a.m", offset, "not a name"), isFalse);
    expect(c.rename("scripts/a.m", offset, "total"), isTrue);
    expect(c.textOf("scripts/a.m"), _a.replaceAll("count", "total"));
    expect(c.textOf("notes.txt"), "Count the count");
    expect(c.renameable("scripts/a.m", 0), isNull);
    expect(c.rename("scripts/a.m", 0, "x"), isFalse);
  });

  testWidgets("the panel searches, asks and replaces; F2 renames", (
    tester,
  ) async {
    final c = make()..open("scripts/a.m");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();

    Future<void> keys(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await keys(LogicalKeyboardKey.keyH);
    await tester.enterText(find.byKey(const ValueKey("searchFiles")), "count");
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Match case").last);
    await tester.tap(find.byTooltip("Match case").last);
    await tester.enterText(find.byKey(const ValueKey("replaceFiles")), "sum");
    await tester.tap(find.text("Replace all").last);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Replace all").last);
    await tester.pumpAndSettle();
    expect(c.textOf("notes.txt"), "sum the sum");

    final editor = find.byWidgetPredicate(
      (w) => w is TextField && w.maxLines == null,
    );
    await tester.tap(editor);
    await tester.pump();
    final field = tester.widget<TextField>(editor).controller!;
    field.selection = TextSelection.collapsed(
      offset: field.text.indexOf("sum = 1"),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, "total");
    await tester.tap(find.text("Rename"));
    await tester.pumpAndSettle();
    expect(c.textOf("scripts/a.m"), contains("Global int total;"));
  });
}
