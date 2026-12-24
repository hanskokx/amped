import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "code_field.dart";
import "support.dart";

void main() {
  testWidgets("the code has a line at column 80", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    final ruler = find.byKey(const ValueKey("ruler"));
    final text = tester.state<EditableTextState>(codeField).renderEditable;
    final eighty =
        text.localToGlobal(Offset.zero).dx +
        80 *
            (TextPainter(
              text: TextSpan(text: "0", style: text.text!.style),
              textDirection: TextDirection.ltr,
            )..layout()).width;
    expect(tester.getTopLeft(ruler).dx, moreOrLessEquals(eighty, epsilon: 2));
    expect(tester.getSize(ruler).width, 1);
  });

  testWidgets("a button wraps long lines, and it is remembered", (
    tester,
  ) async {
    final host = FakeHost();
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, host);
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    bool wraps() => tester.widget<CodeEditor>(find.byType(CodeEditor)).wrap;
    expect(wraps(), isFalse);

    await tester.tap(find.widgetWithText(StudioButton, "Wrap lines"));
    await tester.pumpAndSettle();
    expect(wraps(), isTrue);
    expect(host.store.getBool(SkinStudioController.wrapKey), isTrue);
  });
}
