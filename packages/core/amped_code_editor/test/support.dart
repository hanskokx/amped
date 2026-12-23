import "package:amped_code_editor/amped_code_editor.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

/// A text field with carets of a code editor on it.
class Field {
  Field(String text, {CodeLanguage language = CodeLanguage.maki})
    : controller = CodeController(text: text, language: language) {
    carets = CodeCarets(controller, comments: () => language.comments);
  }

  final CodeController controller;
  late final CodeCarets carets;
  final FocusNode focus = FocusNode();

  String get text => controller.text;

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Focus(
            onKeyEvent: (node, event) => carets.handleKey(event)
                ? KeyEventResult.handled
                : KeyEventResult.ignored,
            child: CodeCaretLayer(
              carets: carets,
              focusNode: focus,
              child: TextField(
                controller: controller,
                focusNode: focus,
                maxLines: null,
                style: const TextStyle(fontSize: 14, height: 1.5),
                inputFormatters: [carets.formatter()],
              ),
            ),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
  }

  /// Where the character at [offset] starts, on screen.
  Offset at(WidgetTester tester, int offset) {
    final editable = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    final caret = editable.getLocalRectForCaret(TextPosition(offset: offset));
    return editable.localToGlobal(caret.center);
  }
}

/// Presses [key] with the modifiers held.
Future<void> press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool control = false,
  bool shift = false,
  bool alt = false,
}) async {
  final held = [
    if (control) LogicalKeyboardKey.controlLeft,
    if (shift) LogicalKeyboardKey.shiftLeft,
    if (alt) LogicalKeyboardKey.altLeft,
  ];
  for (final modifier in held) {
    await tester.sendKeyDownEvent(modifier);
  }
  await tester.sendKeyEvent(key);
  for (final modifier in held.reversed) {
    await tester.sendKeyUpEvent(modifier);
  }
  await tester.pump();
}
