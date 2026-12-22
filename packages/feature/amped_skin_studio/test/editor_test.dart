import "package:amped_maki/amped_maki_core.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/editor/edits.dart";
import "package:amped_skin_studio/src/panels/quick_open.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

TextEditingValue at(String text, int caret) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: caret),
);

void main() {
  test("pairs brackets and quotes as they are typed", () {
    final typing = MakiTyping();
    var value = typing.formatEditUpdate(at("f", 1), at("f(", 2));
    expect(value, at("f()", 2));
    // The closing one is stepped over.
    expect(typing.formatEditUpdate(value, at("f())", 3)), at("f()", 3));
    // Deleting the first of an empty pair takes both.
    expect(typing.formatEditUpdate(value, at("f)", 1)), at("f", 1));
    value = typing.formatEditUpdate(at("x = ", 4), at('x = "', 5));
    expect(value, at('x = ""', 5));
    // Not in a string, before a word, or in plain text.
    expect(
      typing.formatEditUpdate(at('"a "', 3), at('"a ("', 4)).text,
      '"a ("',
    );
    expect(typing.formatEditUpdate(at("a", 0), at("(a", 1)).text, "(a");
    expect(
      MakiTyping(pairs: false).formatEditUpdate(at("", 0), at("(", 1)).text,
      "(",
    );
    // A new line between braces.
    expect(
      typing.formatEditUpdate(at("  f {}", 5), at("  f {\n}", 6)),
      at("  f {\n    \n  }", 10),
    );
  });

  test("comments, indents and outdents lines", () {
    const all = TextSelection(baseOffset: 0, extentOffset: 8);
    const value = TextEditingValue(text: "  a\n\n  b", selection: all);
    final commented = toggleComment(value);
    expect(commented.text, "  // a\n\n  // b");
    expect(toggleComment(commented).text, "  a\n\n  b");
    expect(toggleComment(at("a\nb", 3)).text, "a\n// b");
    expect(indent(value).text, "    a\n\n    b");
    expect(indent(at("ab", 1)), at("a  b", 3));
    expect(outdent(value).text, "a\n\nb");
    expect(outdent(at("\tx", 2)), at("x", 1));
  });

  test("matches brackets outside strings and comments", () {
    const text = 'f(a[0], ")") { // }\n}';
    final tokens = tokenizeMaki(text);
    expect(matchingBrackets(text, tokens, 2), (1, 11));
    expect(matchingBrackets(text, tokens, 12), (11, 1));
    expect(matchingBrackets(text, tokens, 14), (13, text.length - 1));
    expect(matchingBrackets(text, tokens, 0), isNull);
    expect(matchingBrackets("(", tokenizeMaki("("), 1), isNull);
  });

  test("ranks files by name before by path", () {
    final paths = ["scripts/main.m", "m/a.xml", "skin.xml"];
    expect(matchingFiles(paths, "main"), ["scripts/main.m"]);
    expect(matchingFiles(paths, "sm"), ["scripts/main.m", "skin.xml"]);
    expect(matchingFiles(paths, "zz"), isEmpty);
  });

  testWidgets("finds and replaces in a file", (tester) async {
    final project = sampleProject()
      ..files.writeText("notes.txt", "one two One");
    final c = SkinStudioController(project)..open("notes.txt");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(find.byType(TextField).first);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, "Find"), "one");
    await tester.pump();
    expect(find.textContaining("of 2"), findsOneWidget);
    await tester.tap(find.byTooltip("Next match"));
    await tester.tap(find.byTooltip("Previous match"));
    await tester.tap(find.byTooltip("Match case"));
    await tester.pump();
    expect(find.text("1 of 1"), findsOneWidget);
    await tester.tap(find.byTooltip("Match case"));
    await tester.enterText(
      find.widgetWithText(TextField, "Replace with"),
      "1",
    );
    // The first press selects a match, the next replaces it.
    await tester.tap(find.text("Replace"));
    await tester.tap(find.text("Replace"));
    await tester.pump();
    expect(c.textOf("notes.txt"), isNot("one two One"));
    await tester.tap(find.text("Replace all"));
    await tester.pump();
    expect(c.textOf("notes.txt"), "1 two 1");
    expect(find.text("No matches"), findsOneWidget);
    await tester.tap(find.byTooltip("Close"));
    await tester.pump();
    expect(find.text("Replace all"), findsNothing);
  });

  testWidgets("comments with a key, says what a name is and goes to it", (
    tester,
  ) async {
    const script =
        "Global Int count;\nf() {\n}\nSystem.onScriptLoaded() {\n  count = 1;\n}\n";
    final c = SkinStudioController(sampleProject(script: script))
      ..open("scripts/main.m");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    final field = find.byType(TextField).first;
    await tester.tap(field);
    final text = tester.widget<TextField>(field).controller!;
    text.selection = TextSelection.collapsed(
      offset: script.indexOf("count = 1") + 1,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.f12);
    await tester.pump();
    expect(text.selection.baseOffset, script.indexOf("count;"));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    final box = tester.getRect(field);
    final state = tester.state<EditableTextState>(
      find.byType(EditableText).first,
    );
    final caret = state.renderEditable.getLocalRectForCaret(
      TextPosition(offset: script.indexOf("count;") + 2),
    );
    await mouse.moveTo(box.topLeft + Offset(caret.left, caret.center.dy));
    await tester.pump();
    expect(find.textContaining("Global"), findsWidgets);
    expect(
      find.textContaining(RegExp(r"Int\s+count")),
      findsWidgets,
    );
    await mouse.moveTo(Offset.zero);
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.slash);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(c.textOf("scripts/main.m"), startsWith("// Global Int count;"));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(c.textOf("scripts/main.m"), contains("  "));
  });

  testWidgets("opens a file by name", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(find.text("notes.txt"));
    await tester.pump();
    await tester.tap(find.byType(TextField).first);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, "Open a file by name");
    await tester.enterText(field, "main");
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(seconds: 1));
    expect(c.activePath, "scripts/main.m");
    expect(field, findsNothing);
  });
}
