import "package:amped_skin_studio/src/controller/skin_studio_controller.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "code_field.dart";
import "support.dart";

const String _script = """
#include <lib/std.mi>
Global Int count;
System.onScriptLoaded() {
  count = 1;
}
""";

Future<SkinStudioController> _open(WidgetTester tester, String path) async {
  final c = SkinStudioController(sampleProject(script: _script));
  addTearDown(c.dispose);
  await pumpStudio(tester, c, FakeHost());
  c.open(path);
  await tester.pumpAndSettle();
  return c;
}

void main() {
  testWidgets("Cmd or Ctrl+. offers to rename the name at the caret", (
    tester,
  ) async {
    await _open(tester, "scripts/main.m");
    final field = tester.widget<EditableText>(codeField);
    field.focusNode.requestFocus();
    field.controller.selection = TextSelection.collapsed(
      offset: field.controller.text.indexOf("count = 1") + 2,
    );
    await tester.pump();
    for (final modifier in [
      LogicalKeyboardKey.meta,
      LogicalKeyboardKey.control,
    ]) {
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.period);
      await tester.sendKeyUpEvent(modifier);
      await tester.pumpAndSettle();
      expect(find.text("Rename symbol"), findsOne);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text("Rename symbol"), findsNothing);
    }
  });

  testWidgets("a right click renames what was clicked, everywhere", (
    tester,
  ) async {
    final c = await _open(tester, "scripts/main.m");
    final editable = tester.state<EditableTextState>(codeField);
    final at = editable.textEditingValue.text.indexOf("count = 1") + 2;
    final caret = editable.renderEditable.getLocalRectForCaret(
      TextPosition(offset: at),
    );
    await tester.tapAt(
      editable.renderEditable.localToGlobal(caret.center),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("Rename symbol"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).last, "total");
    await tester.tap(find.text("Rename"));
    await tester.pumpAndSettle();

    expect(c.textOf("scripts/main.m"), contains("Global Int total;"));
    expect(c.textOf("scripts/main.m"), contains("total = 1"));
  });

  testWidgets("an id is renamed in the XML from its menu", (tester) async {
    final c = await _open(tester, "skin.xml");
    c.setText(
      "skin.xml",
      '''<skin><bitmap id="play" file="a.png"/><layer image="play"/></skin>''',
    );
    expect(
      c.rename("skin.xml", c.textOf("skin.xml").indexOf("play"), "go.button"),
      isTrue,
    );
    expect(c.textOf("skin.xml"), contains('id="go.button"'));
    expect(c.textOf("skin.xml"), contains('image="go.button"'));
  });
}
