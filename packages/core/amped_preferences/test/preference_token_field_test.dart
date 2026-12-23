import "package:amped_preferences/amped_preferences.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  late List<String> typed;

  setUp(() => typed = []);

  Future<TextEditingController> pump(
    WidgetTester tester,
    String value, {
    bool enabled = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PreferenceTokenField(
            value: value,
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

  testWidgets("the field marks its tokens", (tester) async {
    final controller = await pump(tester, "{a}/x");
    final span = controller.buildTextSpan(
      context: tester.element(find.byType(EditableText)),
      withComposing: false,
    );
    final marked = <String>[];
    span.visitChildren((child) {
      if (child is TextSpan && child.style?.backgroundColor != null) {
        marked.add(child.text!);
      }
      return true;
    });
    expect(marked, ["{a}"]);
  });

  testWidgets("a click on a token in the field still places the cursor", (
    tester,
  ) async {
    final controller = await pump(tester, "{a} - {b}");
    await tester.tapAt(
      (at(tester, 7) + at(tester, 8)) / 2,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(controller.selection.isCollapsed, isTrue);
    expect(controller.selection.baseOffset, inInclusiveRange(6, 9));
    expect(controller.text, "{a} - {b}");
  });

  testWidgets("a read-only field takes no chips", (tester) async {
    final controller = await pump(tester, "x", enabled: false);
    await tester.tap(chip("{a}"));
    await tester.pumpAndSettle();
    expect(controller.text, "x");
  });
}
