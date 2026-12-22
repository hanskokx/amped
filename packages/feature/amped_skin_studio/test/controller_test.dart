import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/painting.dart" show Axis;
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  test("opening a file shows it in a tab, once", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    c.open("scripts/main.m");
    c.open("notes.txt");
    c.open("SCRIPTS/main.m");
    expect(c.openPaths, ["scripts/main.m", "notes.txt"]);
    expect(c.activePath, "scripts/main.m");
    c.open("nothing.txt");
    expect(c.openPaths, hasLength(2));
  });

  test("closing the shown tab shows its neighbor", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    c
      ..open("scripts/main.m")
      ..open("notes.txt")
      ..close("notes.txt");
    expect(c.activePath, "scripts/main.m");
    c.close("scripts/main.m");
    expect(c.activePath, isNull);
    expect(c.openPaths, isEmpty);
  });

  test("an edit is unsaved until saved, or until it is undone", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    c.setText("notes.txt", "changed");
    expect(c.isDirty("notes.txt"), isTrue);
    expect(c.hasUnsavedChanges, isTrue);
    c.setText("notes.txt", "hello");
    expect(c.isDirty("notes.txt"), isFalse);
    c.setText("notes.txt", "again");
    c.markSaved();
    expect(c.hasUnsavedChanges, isFalse);
    expect(c.textOf("notes.txt"), "again");
  });

  test("problems come from analyzing the shown script", () {
    final c = SkinStudioController(
      sampleProject(script: "System.onScriptLoaded() { nope = 1; }"),
    );
    addTearDown(c.dispose);
    c.open("scripts/main.m");
    c.analyzeNow();
    expect(c.allProblems.single.message, "nope is not declared");
    expect(c.problemsIn("scripts/main.m"), hasLength(1));
    c.setText("scripts/main.m", goodScript);
    c.analyzeNow();
    expect(c.allProblems.where((p) => p.severity.name == "error"), isEmpty);
  });

  test("a change is analyzed after the delay", () async {
    final c = SkinStudioController(
      sampleProject(),
      analyzeDelay: const Duration(milliseconds: 10),
    );
    addTearDown(c.dispose);
    c.open("scripts/main.m");
    c.setText("scripts/main.m", "x = ;");
    expect(c.allProblems, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(c.allProblems, isNotEmpty);
  });

  test("compiling writes the .maki beside the script", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    c.open("scripts/main.m");
    final outcome = c.compileActive();
    expect(outcome, isA<Compiled>());
    expect((outcome as Compiled).file, "scripts/main.maki");
    expect(c.project.files.read("scripts/main.maki"), isNotEmpty);
  });

  test("a script with errors is not compiled", () {
    final c = SkinStudioController(
      sampleProject(script: "System.onScriptLoaded() { nope = 1; }"),
    );
    addTearDown(c.dispose);
    c.open("scripts/main.m");
    final outcome = c.compileActive();
    expect(outcome, isA<CompileFailed>());
    expect((outcome as CompileFailed).errors, 1);
    expect(c.project.files.exists("scripts/main.maki"), isFalse);
  });

  test("compiling a file that is no script says so", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    expect(c.compileActive(), isA<NotAScript>());
    c.open("notes.txt");
    expect(c.compileActive(), isA<NotAScript>());
  });

  test("format sets out a script and leaves other files alone", () {
    final c = SkinStudioController(
      sampleProject(script: "Global Int a ;\n  Global   Int b;"),
    );
    addTearDown(c.dispose);
    c.format("scripts/main.m");
    expect(c.textOf("scripts/main.m"), "Global Int a;\nGlobal Int b;\n");
    c.format("notes.txt");
    expect(c.textOf("notes.txt"), "hello");
  });

  test("the language service is kept until a file changes", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final first = c.languageFor("scripts/main.m");
    expect(c.languageFor("scripts/main.m"), same(first));
    c.setText("scripts/main.m", "Global Int a;");
    expect(c.languageFor("scripts/main.m"), isNot(same(first)));
    expect(c.languageFor("notes.txt"), isNull);
  });

  test("a request to reveal a place opens its file", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    c.revealAt("scripts/main.m", 3, 5);
    expect(c.activePath, "scripts/main.m");
    expect(c.reveal!.line, 3);
  });

  test("a split is of two picked tabs", () {
    final project = sampleProject()..files.writeText("more.txt", "");
    final c = SkinStudioController(project);
    addTearDown(c.dispose);
    c
      ..open("scripts/main.m")
      ..split(Axis.horizontal);
    expect(c.splitPair, isNull);
    c
      ..open("notes.txt")
      ..open("more.txt")
      // Nothing is picked, so there is nothing to split with.
      ..split(Axis.horizontal)
      ..pick("more.txt");
    expect(c.canSplit, isFalse);
    c
      ..pick("notes.txt")
      ..pick("notes.txt");
    expect(c.canSplit, isFalse);
    c
      ..pick("scripts/main.m")
      ..split(Axis.horizontal);
    expect(c.splitPair, ("more.txt", "scripts/main.m"));
    expect(c.markedPaths, {"scripts/main.m"});
    // The other half keeps the panes where they are.
    c.activate("scripts/main.m");
    expect(c.splitPair, ("more.txt", "scripts/main.m"));
    c.split(Axis.vertical);
    expect(c.splitAxis, Axis.vertical);
    // A third tab is shown alone, and the split is there again after.
    c.activate("notes.txt");
    expect(c.splitAxis, isNull);
    expect(c.markedPaths, isEmpty);
    c.activate("more.txt");
    expect(c.splitAxis, Axis.vertical);
    c.close("scripts/main.m");
    expect(c.splitPair, isNull);
    c
      ..pick("notes.txt")
      ..split(Axis.horizontal)
      ..unsplit()
      ..unsplit();
    expect(c.splitPair, isNull);
  });

  test("asking about unsaved changes waits for an answer", () async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    c.setText("notes.txt", "changed");
    expect(c.unsavedCount, 1);
    final first = c.askToLeave();
    expect(c.asking, isTrue);
    // A second question cancels the first.
    final second = c.askToLeave();
    expect(await first, LeaveAnswer.cancel);
    c.answerLeave(LeaveAnswer.discard);
    expect(await second, LeaveAnswer.discard);
    expect(c.asking, isFalse);
    c.answerLeave(LeaveAnswer.save);
  });

  test("disposing cancels a question that is open", () async {
    final c = SkinStudioController(sampleProject());
    final answer = c.askToLeave();
    c.dispose();
    expect(await answer, LeaveAnswer.cancel);
  });

  test("compiling everything writes each .maki and counts the errors", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    expect(c.compileAll(), 0);
    expect(c.project.files.exists("scripts/main.maki"), isTrue);
    c.project.files.writeText(
      "scripts/bad.m",
      "System.onScriptLoaded() { x = 1; }",
    );
    expect(c.compileAll(), 1);
    expect(c.project.files.exists("scripts/bad.maki"), isFalse);
    expect(c.allProblems, isNotEmpty);
  });

  test("previewing is a state the view sets", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    var changes = 0;
    c.addListener(() => changes++);
    c.previewing = true;
    c.previewing = true;
    expect(c.previewing, isTrue);
    expect(changes, 1);
  });

  test("the console keeps its lines, bounded, and clears", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    var changes = 0;
    c.addListener(() => changes++);
    c.clearConsole();
    expect(changes, 0);
    c.log("first");
    c.log("second", ConsoleSeverity.error);
    expect(c.consoleLines.map((l) => l.text), ["first", "second"]);
    expect(c.consoleLines.first.severity, ConsoleSeverity.info);
    expect(c.consoleLines.last.severity, ConsoleSeverity.error);
    for (var i = 0; i < SkinStudioController.consoleCapacity; i++) {
      c.log("line $i");
    }
    expect(c.consoleLines, hasLength(SkinStudioController.consoleCapacity));
    expect(c.consoleLines.first.text, "line 0");
    c.clearConsole();
    expect(c.consoleLines, isEmpty);
  });

  test("check lists the project's problems and follows the files", () async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Mine"),
      analyzeDelay: Duration.zero,
    );
    addTearDown(c.dispose);
    expect(c.check(), 0);
    expect(c.issues, isEmpty);
    c.project.files.write("main.bmp", [1, 2, 3]);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.issues.single.code, SkinIssueCode.unreadableImage);
    expect(c.check(), 1);
  });

  test("compileAll leaves out the files that are only included", () {
    final c = SkinStudioController(
      sampleProject(
          script:
              '#include <lib/std.mi>\n#include "part.m"\n'
              "System.onScriptLoaded() {}\n",
        )
        ..files.writeText(
          "scripts/part.m",
          "#ifndef included\n#error include only\n#endif\n",
        ),
    );
    addTearDown(c.dispose);
    expect(c.compileAll(), 0);
    expect(c.project.files.exists("scripts/part.maki"), isFalse);
  });
}
