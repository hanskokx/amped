import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/editor/maki_code_controller.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "code_field.dart";
import "support.dart";

void main() {
  test("XML is split into tags, attributes, strings and comments", () {
    const source = '<!-- a --><a id="x">say "no"</a><b/>';
    expect(
      [for (final t in tokenizeXml(source)) t.text(source)],
      ["<!-- a -->", "<a", "id", '"x"', ">", "</a", ">", "<b", "/>"],
    );
  });

  testWidgets("XML completes tags, attributes and values, and marks a script "
      "that is not there", (tester) async {
    final project = sampleProject()
      ..files.writeText("scripts/main.maki", "x")
      ..files.writeText(
        "extra.xml",
        '<script id="a" file="scripts/gone.maki"/>\n',
      );
    final c = SkinStudioController(project);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("extra.xml");
    await tester.pumpAndSettle();
    expect(
      find.text("scripts/gone.maki is named but is not there"),
      findsOneWidget,
    );
    final field = codeField;
    final text = tester.widget<EditableText>(field).controller;
    expect(text, isA<MakiCodeController>());

    Future<void> type(String value) async {
      // Typing makes the text longer.
      await tester.enterText(field, "");
      await tester.enterText(field, value);
      await tester.pumpAndSettle();
    }

    Future<void> pick(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await type("<scri");
    await pick("script");
    expect(text.text, "<script");
    await type("<script fi");
    await pick("file");
    expect(text.text, '<script file=""');
    expect(text.selection.baseOffset, text.text.length - 1);
    await pick("scripts/main.maki");
    expect(text.text, '<script file="scripts/main.maki"');
    expect(find.textContaining("is named but is not there"), findsNothing);
  });
}
