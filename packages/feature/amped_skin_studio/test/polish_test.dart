import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/cursor_editor.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

void main() {
  testWidgets("a cursor opens as large as the room allows", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..createCursor("normal.cur");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    expect(find.byType(CursorEditor), findsOneWidget);
    expect(find.text("4×"), findsNothing);
    expect(find.byTooltip("Switch between graphics and code"), findsNothing);
  });

  testWidgets("the line the caret is on is marked", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.modern, "Sample"),
    )..open("skin.xml");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final line = find.byKey(const ValueKey("caretLine"));
    final text = tester
        .widget<TextField>(find.byType(TextField).first)
        .controller!;
    text.value = const TextEditingValue(
      text: "one\ntwo\nthree",
      selection: TextSelection.collapsed(offset: 0),
    );
    await tester.pump();
    final first = tester.getTopLeft(line).dy;
    text.selection = const TextSelection.collapsed(offset: 9);
    await tester.pump();
    expect(tester.getTopLeft(line).dy, greaterThan(first));
  });
}
