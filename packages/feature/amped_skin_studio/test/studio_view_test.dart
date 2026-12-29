import "package:amped_shared_ui/design.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/screens/skin_studio_view.dart";
import "package:amped_skin_studio/src/screens/split_drop.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "code_field.dart";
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
    // A file looked at takes the preview tab until it is asked for again.
    await tester.tap(find.text("main.m"));
    await tester.pumpAndSettle();
    expect(c.openPaths, ["scripts/main.m"]);
    await tester.tap(find.text("main.m").first);
    await tester.pumpAndSettle();
    expect(c.isPreviewTab("scripts/main.m"), isFalse);
    await tester.tap(find.text("notes.txt"));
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
    await tester.enterText(codeField, "changed");
    await tester.pump();
    expect(c.isDirty("notes.txt"), isTrue);
    expect(find.byTooltip("Unsaved changes"), findsOneWidget);
    await pickMenu(tester, "File", ["Save"]);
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
    // Said beside the file's own buttons.
    expect(find.text("1 error"), findsOneWidget);
    expect(find.text("nope is not declared"), findsWidgets);
    // Tapping the problem asks the editor to go there.
    await tester.tap(find.text("nope is not declared").last);
    await tester.pumpAndSettle();
    expect(c.reveal, isNotNull);
    c.setText("scripts/main.m", goodScript);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Compile"));
    await tester.pumpAndSettle();
    expect(find.text("Compiled main.maki"), findsOneWidget);
  });

  testWidgets("a text file has no compile or format button", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("notes.txt");
    await tester.pumpAndSettle();
    expect(find.text("Compile"), findsNothing);
    expect(find.text("Format"), findsNothing);
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    expect(find.text("Compile"), findsOneWidget);
    expect(find.text("Format"), findsOneWidget);
  });

  testWidgets("New and Open ask the host", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    for (final label in ["Classic skin", "Modern skin"]) {
      await pickMenu(tester, "File", ["New", label]);
    }
    expect(host.creates, [SkinKind.classic, SkinKind.modern]);
    for (final item in ["Open...", "Open folder..."]) {
      await pickMenu(tester, "File", [item]);
    }
    expect((host.opens, host.folderOpens), (1, 1));
  });

  testWidgets("errors block export and list what to fix", (tester) async {
    final project = sampleProject()
      ..files.writeText("extra.xml", '<bitmap file="gone.png"/>');
    final c = SkinStudioController(project);
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("Export as skin"));
    await tester.pumpAndSettle();
    expect(host.exports, isEmpty);
    expect(find.text("1 problem blocks export"), findsOneWidget);
    expect(find.text("gone.png is named but is not there"), findsOneWidget);
    expect(find.text("extra.xml, line 1"), findsOneWidget);
    await tester.tap(find.text("gone.png is named but is not there"));
    await tester.pumpAndSettle();
    expect(c.activePath, "extra.xml");

    // Fixing it takes it off the list, and the skin exports.
    c.setText("extra.xml", "<groupdef/>");
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("gone.png is named but is not there"), findsNothing);
    await tester.tap(find.text("Export as skin"));
    await tester.pumpAndSettle();
    expect(host.exports, hasLength(1));
  });

  testWidgets("warnings are listed and do not block export", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("Export as skin"));
    await tester.pumpAndSettle();
    expect(host.exports, hasLength(1));
    expect(
      find.text("This script has no compiled main.maki"),
      findsOneWidget,
    );
    // A problem with no line still names its file, and goes to it.
    expect(find.text("main.m"), findsNWidgets(2));
    await tester.tap(find.text("This script has no compiled main.maki"));
    await tester.pumpAndSettle();
    expect(c.activePath, "scripts/main.m");
  });

  testWidgets("a problem in the open script is listed once", (tester) async {
    final c = SkinStudioController(
      sampleProject(script: "System.onScriptLoaded() { nope = 1; }"),
    );
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c
      ..open("scripts/main.m")
      ..analyzeNow();
    await tester.pumpAndSettle();
    await tester.tap(find.text("Export as skin"));
    await tester.pumpAndSettle();
    expect(find.text("main.m, line 1"), findsOneWidget);
  });

  testWidgets("a tab dragged into a half splits, and dragged back ends it", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c
      ..open("scripts/main.m")
      ..open("notes.txt");
    await tester.pumpAndSettle();
    Finder fileTab(String name) => find.descendant(
      of: find.byType(StudioTabStrip),
      matching: find.text(name),
    );
    Future<void> drag(Finder from, Offset to) async {
      final held = await tester.startGesture(tester.getCenter(from));
      await tester.pump(const Duration(milliseconds: 50));
      await held.moveTo(to - const Offset(30, 0));
      await tester.pump();
      await held.moveTo(to);
      await tester.pump();
      await held.up();
      await tester.pumpAndSettle();
    }

    final area = tester.getRect(find.byType(SplitDrop));
    await drag(fileTab("main.m"), area.centerRight - const Offset(20, 0));
    expect(c.splitAxis, Axis.horizontal);
    expect(c.splitPair, ("notes.txt", "scripts/main.m"));
    expect(c.dockedPath, "scripts/main.m");
    // The docked tab is off the bar.
    expect(fileTab("main.m"), findsNothing);
    expect(codeField, findsNWidgets(2));
    // The bar between resizes.
    final before = tester.getSize(codeField.first).width;
    await tester.drag(
      find.byWidgetPredicate(
        (w) => w is MouseRegion && w.cursor == SystemMouseCursors.resizeColumn,
      ),
      const Offset(100, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(codeField.first).width, isNot(before));
    // Working in the docked pane makes its file the active one.
    await tester.tap(codeField.last);
    await tester.pumpAndSettle();
    expect(c.activePath, "scripts/main.m");

    // Its header, dragged back to the tab bar, ends the split.
    final header = find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is PaneHeader && w.path == "scripts/main.m",
      ),
      matching: find.text("main.m"),
    );
    await drag(header, tester.getCenter(fileTab("notes.txt")));
    expect(c.splitPair, isNull);
    expect(fileTab("main.m"), findsOneWidget);

    // Dropped near the bottom, one is above the other; a pane closes it.
    await drag(fileTab("main.m"), area.bottomCenter - const Offset(0, 20));
    expect(c.splitAxis, Axis.vertical);
    await tester.tap(find.byTooltip("Close the split").last);
    await tester.pumpAndSettle();
    expect(c.splitAxis, isNull);
    expect(codeField, findsOneWidget);
    // The active tab dropped to the left goes beside its neighbor.
    c.open("notes.txt");
    await tester.pumpAndSettle();
    await drag(fileTab("notes.txt"), area.centerLeft + const Offset(20, 0));
    expect(c.splitPair, ("notes.txt", "scripts/main.m"));
    expect(c.dockedPath, "notes.txt");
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
    // It stands in the middle of the window, over everything else dimmed.
    final window = tester.getCenter(find.byType(SkinStudioView));
    final box = tester.getCenter(find.byKey(const ValueKey("leave dialog")));
    expect((box - window).distance, lessThan(1));
    expect(
      tester.getSize(find.byType(ModalBarrier).last),
      tester.getSize(find.byType(SkinStudioView)),
    );
    await tester.tap(find.text("Preview"), warnIfMissed: false);
    expect(c.previewing, isFalse, reason: "nothing behind is pressed");
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(await answer, LeaveAnswer.cancel);
    final second = c.askToLeave();
    await tester.pump();
    await tester.tap(find.text("Don’t save"));
    await tester.pump();
    expect(await second, LeaveAnswer.discard);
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
    expect(find.text("1 error"), findsOneWidget);
    expect(c.consoleLines.single.severity, ConsoleSeverity.error);
  });

  testWidgets("the console shows what happened and clears", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await showConsole(tester);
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

  testWidgets("a file that is not a script offers no Compile", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("notes.txt");
    await tester.pumpAndSettle();
    await openPalette(tester);
    await tester.enterText(
      find.widgetWithText(TextField, "Type a command"),
      "Compile",
    );
    await tester.pump();
    expect(find.text("Compile"), findsOneWidget);
  });

  testWidgets("export hands the host an archive", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("Export as skin"));
    await tester.pumpAndSettle();
    expect(host.exports, hasLength(1));
    expect(host.exports.single.$1, isNotEmpty);
  });

  testWidgets("the reference lists classes and searches", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(toolButton("Reference"));
    await tester.pumpAndSettle();
    expect(find.text("Search the reference"), findsOneWidget);
    await tester.tap(find.text("Classes"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AmpedTextField), "setdelay");
    await tester.pumpAndSettle();
    expect(find.textContaining("setDelay"), findsWidgets);
    await tester.enterText(
      find.byType(AmpedTextField),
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
    await tester.enterText(codeField, "a() {");
    await tester.pump();
    await tester.enterText(codeField, "a() {\n");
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
      codeField,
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

  testWidgets("an image is shown at its size", (tester) async {
    final project = sampleProject()
      ..files.write("one.gif", Uint8List.fromList(_onePixelPng));
    final c = SkinStudioController(project);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.runAsync(() async {
      c.open("one.gif");
      await tester.pump();
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pump();
    expect(find.text("1 × 1 pixels"), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets("completion is picked by tapping, closed by Escape, or forced", (
    tester,
  ) async {
    final c = SkinStudioController(
      sampleProject(script: "#include <lib/std.mi>\n"),
    );
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    const typed = "#include <lib/std.mi>\nSystem.";
    await tester.enterText(codeField, typed);
    await tester.pump();
    final before = find.byType(ListView).evaluate().length;
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(ListView).evaluate().length, before - 1);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pump();
    expect(find.byType(ListView).evaluate().length, before);
    final entry = find.descendant(
      of: find.byType(ListView).last,
      matching: find.byType(GestureDetector),
    );
    await tester.tap(entry.first);
    await tester.pump();
    expect(c.textOf("scripts/main.m").length, greaterThan(typed.length));
  });

  testWidgets("a place past the end of the script is not revealed", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.revealAt("scripts/main.m", 9999, 1);
    await tester.pumpAndSettle();
    c.revealAt("scripts/main.m", 1, 99999);
    await tester.pumpAndSettle();
    expect(c.activePath, "scripts/main.m");
  });

  testWidgets("the editor's keys save, compile and format", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    await tester.tap(codeField);
    await tester.pump();
    void change() =>
        c.setText("scripts/main.m", "${c.textOf("scripts/main.m")} ");
    change();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.meta);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.meta);
    change();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.meta);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.meta);
    await tester.pumpAndSettle();
    expect(host.saves, 2);
    expect(
      c.consoleLines.where((l) => l.text.startsWith("Compiled")),
      hasLength(2),
    );
  });

  testWidgets("a classic skin says so, and an image follows its file", (
    tester,
  ) async {
    final project = SkinProject(kind: SkinKind.classic, name: "Old")
      ..files.write("one.gif", Uint8List.fromList(_onePixelPng));
    final c = SkinStudioController(project);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    expect(find.text("Classic skin"), findsOneWidget);
    await tester.runAsync(() async {
      c.open("one.gif");
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await tester.pump();
      project.files.write("one.gif", Uint8List.fromList(_onePixelPng));
      c.open("one.gif");
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    expect(find.text("1 × 1 pixels"), findsOneWidget);
  });

  testWidgets("opening a text file clears the problems of a script", (
    tester,
  ) async {
    final c = SkinStudioController(
      sampleProject(script: "System.onScriptLoaded() { nope = 1; }"),
    );
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("scripts/main.m");
    c.analyzeNow();
    expect(c.problems, isNotEmpty);
    c.open("notes.txt");
    c.analyzeNow();
    expect(c.problems, isEmpty);
  });
}

// A valid PNG of one pixel.
const List<int> _onePixelPng = [
  0x89,
  0x50,
  0x4e,
  0x47,
  0x0d,
  0x0a,
  0x1a,
  0x0a,
  0x00,
  0x00,
  0x00,
  0x0d,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1f,
  0x15,
  0xc4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0d,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9c,
  0x63,
  0xf8,
  0xcf,
  0xc0,
  0xf0,
  0x1f,
  0x00,
  0x05,
  0x00,
  0x01,
  0xff,
  0x89,
  0x99,
  0x3d,
  0x1d,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4e,
  0x44,
  0xae,
  0x42,
  0x60,
  0x82,
];
