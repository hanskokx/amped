import "package:amped_preferences/amped_preferences.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  late List<String> typed;

  setUp(() => typed = []);

  Future<TextEditingController> pump(
    WidgetTester tester,
    String value, {
    bool enabled = true,
    String? fallback,
    String? ending,
    List<(String, String)> presets = const [],
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PreferenceTokenField(
            value: value,
            fallback: fallback,
            ending: ending,
            presets: presets,
            legend: const [("{a}", "Artist"), ("{b}", "Album")],
            onChanged: enabled ? typed.add : null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return tester.widget<TextField>(find.byType(TextField)).controller!;
  }

  Finder chip(String token) => find.descendant(
    of: find.byType(PreferenceLegend),
    matching: find.text(token),
  );

  /// Where the character at [offset] of the field starts.
  Offset at(WidgetTester tester, int offset) {
    final editable = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    final caret = editable.getLocalRectForCaret(TextPosition(offset: offset));
    return editable.localToGlobal(caret.center);
  }

  Future<void> drag(WidgetTester tester, Offset from, Offset to) async {
    final gesture = await tester.startGesture(
      from,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await gesture.moveTo(from + const Offset(0, 30));
    await tester.pump();
    await gesture.moveTo(to);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets("a chip clicked is added at the cursor", (tester) async {
    final controller = await pump(tester, "x/y");
    controller.selection = const TextSelection.collapsed(offset: 2);
    await tester.tap(chip("{b}"));
    await tester.pumpAndSettle();
    expect(controller.text, "x/{b}y");
    expect(controller.selection.baseOffset, 5);
    expect(typed, ["x/{b}y"]);
  });

  testWidgets("with no cursor, a chip clicked goes at the end", (tester) async {
    final controller = await pump(tester, "x/");
    await tester.tap(chip("{a}"));
    await tester.pumpAndSettle();
    expect(controller.text, "x/{a}");
  });

  testWidgets("a chip dragged to the field is added where it drops", (
    tester,
  ) async {
    final controller = await pump(tester, "one two");
    await drag(tester, tester.getCenter(chip("{a}")), at(tester, 4));
    expect(controller.text, "one {a}two");
    expect(typed, ["one {a}two"]);
  });

  testWidgets("a token in the field can be dragged elsewhere", (tester) async {
    final controller = await pump(tester, "{a} - {b}");
    final within = (at(tester, 7) + at(tester, 8)) / 2;
    await drag(tester, within, at(tester, 0));
    expect(controller.text, "{b}{a} - ");
  });

  testWidgets("a token is not split by what is dropped on it", (tester) async {
    final controller = await pump(tester, "{a}");
    await drag(tester, tester.getCenter(chip("{b}")), at(tester, 1));
    expect(controller.text, "{b}{a}");
  });

  testWidgets("changes can be undone, one at a time", (
    tester,
  ) async {
    final controller = await pump(
      tester,
      "{a}",
      fallback: "{b}",
      presets: const [("Default", "{b}")],
    );
    await tester.tap(chip("{b}"));
    await tester.pumpAndSettle();
    expect(controller.text, "{a}{b}");

    await tester.tap(find.text("Default"));
    await tester.pumpAndSettle();
    // Stored empty, which stands for the default.
    expect(typed.last, "");
    expect(controller.text, "{b}");

    await tester.tap(find.byTooltip("Undo"));
    await tester.pumpAndSettle();
    expect(controller.text, "{a}{b}");
    await tester.tap(find.byTooltip("Undo"));
    await tester.pumpAndSettle();
    expect(controller.text, "{a}");
    expect(typed.last, "{a}");
  });

  testWidgets("a ready-made text fills the field in one click", (tester) async {
    final controller = await pump(
      tester,
      "",
      fallback: "{a}",
      presets: const [("Plain", "{a}"), ("Both", "{a}-{b}")],
    );
    await tester.tap(find.text("Both"));
    await tester.pumpAndSettle();
    expect(controller.text, "{a}-{b}");
    expect(typed.last, "{a}-{b}");
    // The default one is stored empty, and still shown.
    await tester.tap(find.text("Plain"));
    await tester.pumpAndSettle();
    expect(controller.text, "{a}");
    expect(typed.last, "");
  });

  testWidgets("the default stays filled in, pills and all, out of use", (
    tester,
  ) async {
    final controller = await pump(
      tester,
      "",
      fallback: "{a}",
      presets: const [("Plain", "{a}"), ("Both", "{a}-{b}")],
    );
    // Filled in before the field is ever used.
    expect(controller.text, "{a}");
    await tester.tap(find.text("Both"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Plain"));
    await tester.pumpAndSettle();
    // The empty value coming back does not empty it.
    expect(controller.text, "{a}");
  });

  testWidgets("a line shows where a held token would land, and the text "
      "holds still", (tester) async {
    final controller = await pump(tester, "{a} - {b}.{a}");
    final field = tester.getRect(find.byType(EditableText));
    final line = find.byKey(const ValueKey("token-drop-line"));
    final gesture = await tester.startGesture(
      tester.getCenter(chip("{b}")),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(0, -30));
    final seen = <double>[];
    for (var x = field.left + 2; x < field.left + 320; x += 3) {
      await gesture.moveTo(Offset(x, field.center.dy));
      await tester.pump();
      expect(controller.text, "{a} - {b}.{a}");
      final at = tester.getRect(line).left;
      if (seen.isEmpty || seen.last != at) seen.add(at);
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(line, findsNothing);
    expect(seen.length, greaterThan(2));
    expect(seen, [...seen]..sort());
  });

  testWidgets("the field marks its tokens with rounded boxes", (
    tester,
  ) async {
    await pump(tester, "{a}/x");
    await tester.pumpAndSettle();
    final marks = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .where((mark) => mark.borderRadius == BorderRadius.circular(100));
    expect(marks, hasLength(1));
  });

  testWidgets("a click on a token in the field selects it", (tester) async {
    final controller = await pump(tester, "{a} - {b}");
    await tester.tapAt(
      (at(tester, 7) + at(tester, 8)) / 2,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(
      controller.selection,
      const TextSelection(baseOffset: 6, extentOffset: 9),
    );
    expect(controller.text, "{a} - {b}");
  });

  testWidgets("a token shows its braces only while it is selected", (
    tester,
  ) async {
    final controller = await pump(tester, "{a} - {b}");
    // The braces in sight, by their place in the text.
    List<bool> braces() {
      final editable = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      final seen = <bool>[];
      editable.renderEditable.text!.visitChildren((span) {
        if (span case TextSpan(text: "{" || "}", :final style)) {
          seen.add(style?.color != Colors.transparent);
        }
        return true;
      });
      return seen;
    }

    expect(braces(), [false, false, false, false]);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    await tester.pumpAndSettle();
    expect(braces(), [true, true, false, false]);
    controller.selection = const TextSelection.collapsed(offset: 0);
    await tester.pumpAndSettle();
    expect(braces(), [false, false, false, false]);
  });

  testWidgets("a token is deleted whole, from either side", (tester) async {
    final controller = await pump(tester, "{a} - {b}");
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    controller.selection = const TextSelection.collapsed(offset: 9);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    expect(controller.text, "{a} - ");
    expect(typed.last, "{a} - ");
    controller.selection = const TextSelection.collapsed(offset: 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(controller.text, " - ");
  });

  testWidgets("a selection that cuts a token takes all of it", (tester) async {
    final controller = await pump(tester, "x{a}y");
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 2);
    expect(
      controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 4),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    expect(controller.text, "y");
  });

  testWidgets("the arrow keys step over a token", (tester) async {
    final controller = await pump(tester, "x{a}y");
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    controller.selection = const TextSelection.collapsed(offset: 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(controller.selection.baseOffset, 4);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(controller.selection.baseOffset, 1);
  });

  testWidgets("an empty field holds the fallback, ready to edit", (
    tester,
  ) async {
    final controller = await pump(tester, "", fallback: "{a}/x");
    expect(controller.text, "{a}/x");
    await tester.tap(find.byType(TextField), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(controller.text, "{a}/x");
    expect(typed, isEmpty, reason: "nothing has been changed yet");
  });

  testWidgets("a chip clicked on an empty field adds to the fallback", (
    tester,
  ) async {
    final controller = await pump(
      tester,
      "",
      fallback: "{a}/x.ext",
      ending: ".ext",
    );
    await tester.tap(chip("{b}"));
    await tester.pumpAndSettle();
    expect(controller.text, "{a}/x{b}.ext");
    expect(typed, ["{a}/x{b}.ext"]);
  });

  testWidgets("a chip dragged over an empty field shows the fallback", (
    tester,
  ) async {
    final controller = await pump(tester, "", fallback: "{a}/x");
    final field = tester.getRect(find.byType(EditableText));
    await drag(
      tester,
      tester.getCenter(chip("{b}")),
      field.centerLeft + const Offset(1, 0),
    );
    expect(controller.text, "{b}{a}/x");
  });

  testWidgets("a field cleared while typing stays empty", (tester) async {
    final controller = await pump(tester, "", fallback: "{a}/x");
    await tester.tap(find.byType(TextField), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), "");
    await tester.pumpAndSettle();
    expect(controller.text, isEmpty);
    await tester.tap(chip("{b}"));
    await tester.pumpAndSettle();
    expect(controller.text, "{b}");
  });

  testWidgets("a read-only field takes no chips", (tester) async {
    final controller = await pump(tester, "x", enabled: false);
    await tester.tap(chip("{a}"));
    await tester.pumpAndSettle();
    expect(controller.text, "x");
  });
}
