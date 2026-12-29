import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/commands/edit_target.dart";
import "package:amped_skin_studio/src/commands/studio_command_id.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "code_field.dart";
import "support.dart";

void main() {
  String? clipboard;

  void mockClipboard(WidgetTester tester) {
    clipboard = null;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == "Clipboard.setData") {
          clipboard = (call.arguments as Map)["text"] as String;
        }
        if (call.method == "Clipboard.getData") return {"text": clipboard};
        if (call.method == "Clipboard.hasStrings") {
          return {"value": clipboard != null};
        }
        return null;
      },
    );
  }

  group("a text field", () {
    late TextEditingController text;
    late FocusNode focus;
    late bool menuOpen;

    Future<EditTarget> field(WidgetTester tester) async {
      mockClipboard(tester);
      text = TextEditingController(text: "abcdef");
      focus = FocusNode();
      menuOpen = false;
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextField(controller: text, focusNode: focus),
          ),
        ),
      );
      final target = EditTarget(menuOpen: () => menuOpen);
      addTearDown(target.dispose);
      focus.requestFocus();
      await tester.pumpAndSettle();
      text.selection = const TextSelection(baseOffset: 1, extentOffset: 3);
      await tester.pump();
      return target;
    }

    Future<void> run(
      WidgetTester tester,
      EditTarget target,
      StudioCommandId id,
    ) async {
      target.states[id]!.run!();
      await tester.pumpAndSettle();
    }

    testWidgets("is copied, cut and pasted", (tester) async {
      final target = await field(tester);
      expect(target.typing, isTrue);
      await run(tester, target, StudioCommandId.copy);
      expect(clipboard, "bc");
      await run(tester, target, StudioCommandId.cut);
      expect(text.text, "adef");
      await run(tester, target, StudioCommandId.paste);
      expect(text.text, "abcdef");
    });

    testWidgets("takes back typing", (tester) async {
      final target = await field(tester);
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(find.byType(TextField), "xyz");
      await tester.pump(const Duration(seconds: 1));
      await run(tester, target, StudioCommandId.undo);
      expect(text.text, "abcdef");
      await run(tester, target, StudioCommandId.redo);
      expect(text.text, "xyz");
    });

    testWidgets("is selected whole", (tester) async {
      final target = await field(tester);
      await run(tester, target, StudioCommandId.selectAll);
      expect(text.selection.start, 0);
      expect(text.selection.end, 6);
      await run(tester, target, StudioCommandId.delete);
      expect(text.text, isEmpty);
    });

    testWidgets("stays the target while a menu is open", (tester) async {
      final target = await field(tester);
      menuOpen = true;
      focus.unfocus();
      await tester.pumpAndSettle();
      expect(target.typing, isTrue);
      menuOpen = false;
      focus.requestFocus();
      await tester.pumpAndSettle();
      focus.unfocus();
      await tester.pumpAndSettle();
      expect(target.typing, isFalse);
      expect(target.states, isEmpty);
    });
  });

  group("the code editor", () {
    Future<EditTarget> editor(WidgetTester tester, String script) async {
      mockClipboard(tester);
      final c = SkinStudioController(sampleProject(script: script));
      addTearDown(c.dispose);
      await pumpStudio(tester, c, FakeHost());
      c.open("scripts/main.m");
      await tester.pumpAndSettle();
      await tester.tap(codeField);
      await tester.pumpAndSettle();
      final target = EditTarget(menuOpen: () => false);
      addTearDown(target.dispose);
      return target;
    }

    testWidgets("copies the line where nothing is selected", (tester) async {
      final target = await editor(tester, "one\ntwo\n");
      tester
          .widget<EditableText>(codeField)
          .controller
          .selection = const TextSelection.collapsed(
        offset: 1,
      );
      target.states[StudioCommandId.copy]!.run!();
      await tester.pumpAndSettle();
      expect(clipboard, "one\n");
    });

    testWidgets("copies every selection of several carets", (tester) async {
      final target = await editor(tester, "one one\n");
      tester.widget<EditableText>(codeField).controller.selection =
          const TextSelection(baseOffset: 0, extentOffset: 3);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      target.states[StudioCommandId.copy]!.run!();
      await tester.pumpAndSettle();
      expect(clipboard, "one\none");
    });

    testWidgets("deletes and pastes at every caret", (tester) async {
      final target = await editor(tester, "one one\n");
      final field = tester.widget<EditableText>(codeField).controller;
      Future<void> twoCarets() async {
        field.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
      }

      Future<void> run(StudioCommandId id) async {
        target.states[id]!.run!();
        // Typing is taken into the undo history after a moment.
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
      }

      await tester.pump(const Duration(seconds: 1));
      await twoCarets();
      await run(StudioCommandId.delete);
      expect(field.text, " \n");
      await run(StudioCommandId.undo);
      expect(field.text, "one one\n");
      clipboard = "two";
      await twoCarets();
      await run(StudioCommandId.paste);
      expect(field.text, "two two\n");
    });
  });
}
