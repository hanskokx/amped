import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

void main() {
  testWidgets("opening files from the tree makes tabs", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    expect(
      find.text("Choose a file from the list to open it."),
      findsOneWidget,
    );
    await tester.tap(find.text("notes.txt"));
    await tester.pumpAndSettle();
    expect(c.openPaths, ["notes.txt"]);
    await tester.tap(find.text("main.m"));
    await tester.pumpAndSettle();
    expect(c.openPaths, hasLength(2));
    expect(find.text("Modern skin"), findsOneWidget);
    await tester.tap(find.byTooltip("Close main.m"));
    await tester.pumpAndSettle();
    expect(c.openPaths, ["notes.txt"]);
  });

  testWidgets("typing marks the tab unsaved; Save clears it", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    c.open("notes.txt");
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), "changed");
    await tester.pump();
    expect(c.isDirty("notes.txt"), isTrue);
    expect(find.byTooltip("Unsaved changes"), findsOneWidget);
    await tester.tap(find.text("Save"));
    await tester.pumpAndSettle();
    expect(host.saves, 1);
    expect(c.hasUnsavedChanges, isFalse);
  });

  testWidgets("compile reports an error, then success", (tester) async {
    final c = SkinStudioController(
      sampleProject(script: "System.onScriptLoaded() { nope = 1; }"),
    );
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    await tester.tap(find.text("Compile"));
    await tester.pumpAndSettle();
    // In the toolbar's status and in the console.
    expect(find.text("1 error"), findsNWidgets(2));
    expect(find.text("nope is not declared"), findsWidgets);
    // Tapping the problem asks the editor to go there.
    await tester.tap(find.text("nope is not declared").last);
    await tester.pumpAndSettle();
    expect(c.reveal, isNotNull);
    c.setText("scripts/main.m", goodScript);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Compile"));
    await tester.pumpAndSettle();
    expect(find.text("Compiled main.maki"), findsNWidgets(2));
  });

  testWidgets("compile and format on a text file", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("notes.txt");
    await tester.pumpAndSettle();
    await tester.tap(find.text("Compile"));
    await tester.pumpAndSettle();
    expect(
      find.text("Open a Maki script (.m) to compile it."),
      findsNWidgets(2),
    );
    await tester.tap(find.text("Format"));
    await tester.pumpAndSettle();
    expect(c.textOf("notes.txt"), "hello");
  });

  testWidgets("New and Open ask the host", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("New"));
    await tester.tap(find.text("Open..."));
    expect(host.creates, 1);
    expect(host.opens, 1);
  });

  testWidgets("a split shows two files and the bar resizes them", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c
      ..open("scripts/main.m")
      ..open("notes.txt");
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Split side by side"));
    await tester.pumpAndSettle();
    expect(c.splitAxis, Axis.horizontal);
    expect(find.byType(TextField), findsNWidgets(2));
    final bar = find.byWidgetPredicate(
      (w) => w is MouseRegion && w.cursor == SystemMouseCursors.resizeColumn,
    );
    final before = tester.getSize(find.byType(TextField).first).width;
    await tester.drag(
      find.byType(MouseRegion).evaluate().isEmpty
          ? bar
          : find.byWidgetPredicate(
              (w) =>
                  w is MouseRegion &&
                  w.cursor == SystemMouseCursors.resizeColumn,
            ),
      const Offset(100, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(TextField).first).width, isNot(before));
    // Pick which file the second pane shows.
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text("main.m").last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Split top and bottom"));
    await tester.pumpAndSettle();
    expect(c.splitAxis, Axis.vertical);
    await tester.tap(find.byTooltip("Close the split"));
    await tester.pumpAndSettle();
    expect(c.splitAxis, isNull);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets("the question about unsaved changes is answered in the window", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.setText("notes.txt", "changed");
    final answer = c.askToLeave();
    await tester.pump();
    expect(find.text("Save your changes?"), findsOneWidget);
    expect(find.text("1 file has changes that aren’t saved."), findsOneWidget);
    await tester.tap(find.text("Don’t save"));
    await tester.pump();
    expect(await answer, LeaveAnswer.discard);
    expect(find.text("Save your changes?"), findsNothing);
    final again = c.askToLeave();
    await tester.pump();
    await tester.tap(find.text("Cancel"));
    expect(await again, LeaveAnswer.cancel);
    final third = c.askToLeave();
    await tester.pump();
    await tester.tap(find.text("Save").last);
    expect(await third, LeaveAnswer.save);
  });

  testWidgets("Preview compiles and puts the skin on; again takes it off", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("Preview"));
    await tester.pumpAndSettle();
    expect(host.previews, 1);
    expect(c.previewing, isTrue);
    expect(c.project.files.exists("scripts/main.maki"), isTrue);
    await tester.tap(find.text("Stop preview"));
    await tester.pumpAndSettle();
    expect(host.stops, 1);
    expect(c.previewing, isFalse);
  });

  testWidgets("a skin with script errors is not put on", (tester) async {
    final c = SkinStudioController(
      sampleProject(script: "System.onScriptLoaded() { nope = 1; }"),
    );
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("Preview"));
    await tester.pumpAndSettle();
    expect(host.previews, 0);
    // In the toolbar's status and in the console.
    expect(find.text("1 error"), findsNWidgets(2));
    expect(c.consoleLines.single.severity, ConsoleSeverity.error);
  });

  testWidgets("the console shows what happened and clears", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    expect(find.text("Nothing reported yet"), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, "Clear"))
          .onPressed,
      isNull,
    );
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    await tester.tap(find.text("Compile"));
    await tester.pumpAndSettle();
    expect(find.text("Compiled main.maki"), findsNWidgets(2));
    await tester.tap(find.text("Preview"));
    await tester.pumpAndSettle();
    expect(find.text("Preview started"), findsOneWidget);
    await tester.tap(find.text("Stop preview"));
    await tester.pumpAndSettle();
    expect(find.text("Preview stopped"), findsOneWidget);
    expect(c.consoleLines, hasLength(3));
    await tester.tap(find.text("Clear"));
    await tester.pumpAndSettle();
    expect(c.consoleLines, isEmpty);
    expect(find.text("Nothing reported yet"), findsOneWidget);
  });

  testWidgets("compiling a file that is not a script warns in the console", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("notes.txt");
    await tester.pumpAndSettle();
    await tester.tap(find.text("Compile"));
    await tester.pumpAndSettle();
    expect(c.consoleLines.single.severity, ConsoleSeverity.warning);
  });

  testWidgets("export hands the host an archive", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("Export"));
    await tester.pumpAndSettle();
    expect(host.exports, hasLength(1));
    expect(host.exports.single.$1, isNotEmpty);
  });

  testWidgets("the reference lists classes and searches", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(find.byTooltip("Reference"));
    await tester.pumpAndSettle();
    expect(find.text("Search the reference"), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, ""), "setdelay");
    await tester.pumpAndSettle();
    expect(find.textContaining("setDelay"), findsWidgets);
    await tester.enterText(
      find.widgetWithText(TextField, "setdelay"),
      "zzzzqq",
    );
    await tester.pumpAndSettle();
    expect(find.text("Nothing in the reference matches."), findsOneWidget);
  });

  testWidgets("a file that is neither text nor image can't be shown", (
    tester,
  ) async {
    final project = sampleProject()
      ..files.write("data.bin", Uint8List.fromList([1, 2, 3]));
    final c = SkinStudioController(project);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("data.bin");
    await tester.pumpAndSettle();
    expect(find.text("This file can't be shown here."), findsOneWidget);
  });

  testWidgets("a broken image says it can't be shown", (tester) async {
    final project = sampleProject()
      ..files.write("bad.png", Uint8List.fromList([1, 2, 3]));
    final c = SkinStudioController(project);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("bad.png");
    await tester.pumpAndSettle();
    expect(find.text("This file can't be shown here."), findsOneWidget);
  });

  testWidgets("the editor indents a new line after a brace", (tester) async {
    final c = SkinStudioController(sampleProject(script: ""));
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), "a() {");
    await tester.pump();
    await tester.enterText(find.byType(TextField), "a() {\n");
    await tester.pump();
    expect(c.textOf("scripts/main.m"), "a() {\n  ");
  });

  testWidgets("completion appears after a dot and is accepted", (tester) async {
    final c = SkinStudioController(
      sampleProject(script: "#include <lib/std.mi>\n"),
    );
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      "#include <lib/std.mi>\nSystem.",
    );
    await tester.pump();
    final suggestions = find.byType(ListView);
    final before = suggestions.evaluate().length;
    expect(before, greaterThan(2));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(
      c.textOf("scripts/main.m").length,
      greaterThan("#include <lib/std.mi>\nSystem.".length),
    );
    expect(find.byType(ListView).evaluate().length, before - 1);
  });
}
