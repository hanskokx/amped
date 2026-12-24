import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/editor/code_editor.dart";
import "package:amped_skin_studio/src/editor/edits.dart";
import "package:amped_skin_studio/src/editor/folding.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

const String _source = """
function a() {
  if (b) {
    c();

    d();
  }
}
e();""";

TextEditingValue _at(String text, int offset) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: offset),
);

void main() {
  test("indented lines fold under the one above, and are as deep", () {
    expect(foldRegions(_source), {0: 5, 1: 4});
    expect(indentLevels(_source), [0, 1, 2, 2, 2, 1, 0, 0]);
  });

  test("lines move, copy and go", () {
    const text = "a\nbb\nc";
    expect(moveLines(_at(text, 3), down: true).text, "a\nc\nbb");
    expect(moveLines(_at(text, 3), down: false).text, "bb\na\nc");
    expect(moveLines(_at(text, 3), down: false).selection.baseOffset, 1);
    expect(moveLines(_at(text, 0), down: false).text, text);
    expect(moveLines(_at(text, 5), down: true).text, text);
    expect(moveLines(_at("\nx", 2), down: false).text, "x\n");
    expect(duplicateLines(_at(text, 3)).text, "a\nbb\nbb\nc");
    expect(deleteLines(_at(text, 3)).text, "a\nc");
    expect(deleteLines(_at(text, 5)).text, "a\nbb");
    const none = TextEditingValue(text: text);
    expect(moveLines(none, down: true), none);
    expect(duplicateLines(none), none);
    expect(deleteLines(none), none);
    expect(selectNext(none), none);
  });

  test("the word is picked, then the next place it is said", () {
    var value = selectNext(_at("ab cd ab", 1));
    expect((value.selection.start, value.selection.end), (0, 2));
    value = selectNext(value);
    expect((value.selection.start, value.selection.end), (6, 8));
    value = selectNext(value);
    expect((value.selection.start, value.selection.end), (0, 2));
    expect(selectNext(_at("  ", 1)).selection.isCollapsed, isTrue);
  });

  testWidgets("a block folds and opens, and a line is gone to", (tester) async {
    var text = _source;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
        supportedLocales: SkinStudioLocalizations.supportedLocales,
        home: Scaffold(
          body: MakiCodeEditor(
            path: "scripts/a.maki",
            text: _source,
            onChanged: (value) => text = value,
            problems: const [],
            service: () => null,
            breakpoints: const {3, 8},
            currentLine: 8,
          ),
        ),
      ),
    );
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField)).controller!;
    String numbers() => tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? "")
        .firstWhere((t) => t.startsWith("1\n"));

    Future<void> command(
      LogicalKeyboardKey key, {
      bool shift = false,
      bool alt = false,
      bool control = true,
    }) async {
      final held = [
        if (control) LogicalKeyboardKey.controlLeft,
        if (shift) LogicalKeyboardKey.shiftLeft,
        if (alt) LogicalKeyboardKey.altLeft,
      ];
      for (final k in held) {
        await tester.sendKeyDownEvent(k);
      }
      await tester.sendKeyEvent(key);
      for (final k in held) {
        await tester.sendKeyUpEvent(k);
      }
      await tester.pump();
    }

    // Where the line holding [part] is drawn.
    double top(String part) => tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable
        .getBoxesForSelection(
          TextSelection(
            baseOffset: _source.indexOf(part),
            extentOffset: _source.indexOf(part) + 1,
          ),
        )
        .first
        .top;
    final third = top("if");

    await tester.tap(find.byKey(const ValueKey(("fold", 1))));
    await tester.pump();
    expect(numbers(), "1\n7\n8");
    // What was hidden takes no room: the next line moves right up.
    expect(top("e();") - top("function"), lessThan(third * 2.5));
    expect(text, _source);
    await tester.tap(find.byKey(const ValueKey(("fold", 1))));
    await tester.pump();
    expect(numbers(), "1\n2\n3\n4\n5\n6\n7\n8");

    // By key, around the caret; a caret inside opens it again.
    await tester.tap(find.byType(TextField));
    await tester.pump();
    field.selection = TextSelection.collapsed(offset: _source.indexOf("c()"));
    await tester.pump();
    await command(LogicalKeyboardKey.bracketLeft, alt: true);
    expect(numbers(), "1\n2\n6\n7\n8");
    await command(LogicalKeyboardKey.bracketRight, alt: true);
    expect(numbers(), contains("3"));
    await command(LogicalKeyboardKey.bracketLeft, alt: true);
    field.selection = TextSelection.collapsed(offset: _source.indexOf("d()"));
    await tester.pump();
    expect(numbers(), contains("3"));

    await command(LogicalKeyboardKey.keyG);
    await tester.enterText(find.byKey(const ValueKey("goToLine")), "8");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(field.selection.baseOffset, _source.indexOf("e();"));

    await command(LogicalKeyboardKey.arrowUp, alt: true, control: false);
    expect(field.text.split("\n")[6], "e();");
    await command(
      LogicalKeyboardKey.arrowDown,
      alt: true,
      shift: true,
      control: false,
    );
    expect("e();".allMatches(field.text), hasLength(2));
    await command(LogicalKeyboardKey.keyK, shift: true);
    expect("e();".allMatches(field.text), hasLength(1));
    field.selection = TextSelection.collapsed(
      offset: field.text.indexOf("e();"),
    );
    await tester.pump();
    await command(LogicalKeyboardKey.keyD);
    expect(field.selection.isCollapsed, isFalse);
    // Every place the word is said gets a caret.
    await command(LogicalKeyboardKey.keyL, shift: true);
    expect(find.byKey(const ValueKey("extraCarets")), findsOneWidget);
  });
}
