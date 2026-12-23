import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const String _source = "one = 1;\ntwo = 2;\nx\nsix = 6;";

/// Drags with Alt held from one character of [field] to another.
Future<void> _boxDrag(
  WidgetTester tester,
  Field field,
  int from,
  int to,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
  final drag = await tester.startGesture(
    field.at(tester, from),
    kind: PointerDeviceKind.mouse,
  );
  await drag.moveTo(field.at(tester, to));
  await drag.up();
  await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
  await tester.pump();
}

void main() {
  testWidgets("an Alt drag picks a box that typing fills", (tester) async {
    final field = Field(_source);
    await field.pump(tester);
    // The first three letters of every line long enough to reach the box.
    await _boxDrag(tester, field, 0, _source.indexOf("six") + 3);
    expect(
      [for (final s in field.carets.all) s.textInside(field.text)],
      ["one", "two", "x", "six"],
    );
    // As typing does: over the field's own selection, here the last one.
    final primary = field.controller.selection;
    tester
        .state<EditableTextState>(find.byType(EditableText))
        .userUpdateTextEditingValue(
          TextEditingValue(
            text: field.text.replaceRange(primary.start, primary.end, "n"),
            selection: TextSelection.collapsed(offset: primary.start + 1),
          ),
          SelectionChangedCause.keyboard,
        );
    await tester.pump();
    expect(field.text, "n = 1;\nn = 2;\nn\nn = 6;");
    expect(field.carets.extras, hasLength(3));
    expect(find.byKey(const ValueKey("extraCarets")), findsOneWidget);

    await press(tester, LogicalKeyboardKey.backspace);
    expect(field.text, " = 1;\n = 2;\n\n = 6;");
    await press(tester, LogicalKeyboardKey.escape);
    expect(field.carets.several, isFalse);
  });

  testWidgets("a box starting past a short line leaves it out", (tester) async {
    final field = Field(_source);
    await field.pump(tester);
    await _boxDrag(tester, field, 4, _source.indexOf("six") + 5);
    expect(
      [for (final s in field.carets.all) s.textInside(field.text)],
      ["=", "=", "="],
    );
  });

  testWidgets("an Alt click adds a caret and takes it away", (tester) async {
    final field = Field(_source);
    await field.pump(tester);
    field.controller.selection = const TextSelection.collapsed(offset: 0);
    Future<void> click(int offset) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.tapAt(field.at(tester, offset));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pump(const Duration(seconds: 1));
    }

    await click(9);
    expect(field.carets.extras, hasLength(1));
    await click(9);
    expect(field.carets.several, isFalse);
    await click(9);
    // A plain click goes back to one.
    await tester.tapAt(field.at(tester, 3));
    await tester.pump(const Duration(seconds: 1));
    expect(field.carets.several, isFalse);
  });

  testWidgets("carets are added by key and move together", (tester) async {
    final field = Field(_source);
    await field.pump(tester);
    field.controller.selection = const TextSelection.collapsed(offset: 0);
    await press(tester, LogicalKeyboardKey.arrowDown, control: true, alt: true);
    await press(tester, LogicalKeyboardKey.arrowDown, control: true, alt: true);
    expect({for (final s in field.carets.all) s.baseOffset}, {0, 9, 18});
    await press(tester, LogicalKeyboardKey.end);
    await press(tester, LogicalKeyboardKey.arrowLeft, shift: true);
    expect(
      {for (final s in field.carets.all) s.textInside(field.text)},
      {";", "x"},
    );
    await press(tester, LogicalKeyboardKey.delete);
    expect(field.text, "one = 1\ntwo = 2\n\nsix = 6;");
    await press(tester, LogicalKeyboardKey.enter);
    expect(field.text, "one = 1\n\ntwo = 2\n\n\n\nsix = 6;");
  });

  testWidgets("occurrences are picked one by one or all at once", (
    tester,
  ) async {
    final field = Field("ab x ab x ab");
    await field.pump(tester);
    field.controller.selection = const TextSelection.collapsed(offset: 1);
    await press(tester, LogicalKeyboardKey.keyD, control: true);
    await press(tester, LogicalKeyboardKey.keyD, control: true);
    expect(field.carets.all, hasLength(2));
    await press(tester, LogicalKeyboardKey.escape);
    await press(tester, LogicalKeyboardKey.keyL, control: true, shift: true);
    expect(field.carets.all, hasLength(3));
    field.carets.type("cd");
    expect(field.text, "cd x cd x cd");
    // Pasted lines go one to a caret.
    field.carets.type("1\n2\n3");
    expect(field.text, "cd1 x cd2 x cd3");
    // A change from elsewhere leaves one caret.
    field.controller.text = "new";
    expect(field.carets.several, isFalse);
  });

  testWidgets("copying and cutting take every selection, or the line", (
    tester,
  ) async {
    final clipboard = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == "Clipboard.setData") {
          clipboard.add((call.arguments as Map)["text"] as String);
        }
        return null;
      },
    );
    final field = Field("aa\nbb");
    await field.pump(tester);
    field.controller.selection = const TextSelection.collapsed(offset: 1);
    await press(tester, LogicalKeyboardKey.keyC, control: true);
    await press(tester, LogicalKeyboardKey.keyX, control: true);
    expect(clipboard, ["aa\n", "aa\n"]);
    expect(field.text, "bb");
    field.carets.select(const [
      TextSelection(baseOffset: 0, extentOffset: 1),
      TextSelection(baseOffset: 1, extentOffset: 2),
    ]);
    await press(tester, LogicalKeyboardKey.keyX, control: true);
    expect(clipboard.last, "b\nb");
    expect(field.text, "");
  });

  testWidgets("the line commands answer their keys", (tester) async {
    final field = Field("a\nb");
    await field.pump(tester);
    field.controller.selection = const TextSelection.collapsed(offset: 0);
    await press(tester, LogicalKeyboardKey.arrowDown, alt: true);
    expect(field.text, "b\na");
    await press(tester, LogicalKeyboardKey.arrowUp, alt: true, shift: true);
    expect(field.text, "b\na\na");
    await press(tester, LogicalKeyboardKey.keyK, control: true, shift: true);
    expect(field.text, "b\na");
    await press(tester, LogicalKeyboardKey.enter, control: true);
    expect(field.text, "b\na\n");
    await press(tester, LogicalKeyboardKey.bracketRight, control: true);
    expect(field.text, "b\na\n  ");
    await press(tester, LogicalKeyboardKey.bracketLeft, control: true);
    await press(tester, LogicalKeyboardKey.slash, control: true);
    field.controller.selection = const TextSelection.collapsed(offset: 0);
    await press(tester, LogicalKeyboardKey.keyL, control: true);
    expect(field.controller.selection.textInside(field.text), "b\n");
    await press(tester, LogicalKeyboardKey.keyA, alt: true, shift: true);
    expect(field.text, startsWith("/* b"));
    // A box of carets comments all its lines.
    field.controller.text = "a\nb";
    field.carets.select(const [
      TextSelection.collapsed(offset: 0),
      TextSelection.collapsed(offset: 2),
    ]);
    await press(tester, LogicalKeyboardKey.slash, control: true);
    expect(field.text, "// a\n// b");
    field.controller.selection = const TextSelection(
      baseOffset: 0,
      extentOffset: 9,
    );
    await press(tester, LogicalKeyboardKey.keyI, alt: true, shift: true);
    expect(field.carets.all, hasLength(2));
  });
}
