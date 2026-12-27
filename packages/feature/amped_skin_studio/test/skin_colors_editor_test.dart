import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "code_field.dart";
import "support.dart";

/// Opens [path], holding [text], in the studio.
Future<SkinStudioController> openText(
  WidgetTester tester,
  String path,
  String text,
) async {
  final project = sampleProject()..files.writeText(path, text);
  final c = SkinStudioController(project);
  addTearDown(c.dispose);
  await pumpStudio(tester, c, FakeHost());
  c.open(path);
  await tester.pumpAndSettle();
  return c;
}

CodeController shown(WidgetTester tester) =>
    tester.widget<EditableText>(codeField).controller as CodeController;

void main() {
  testWidgets("the playlist and visualization colors are highlighted", (
    tester,
  ) async {
    final c = await openText(tester, "PlEdit.txt", "[Text]\n");
    expect(shown(tester).spans, isNotEmpty);
    c.project.files.writeText("viscolor.txt", "1,2,3\n");
    c.open("viscolor.txt");
    await tester.pumpAndSettle();
    expect(shown(tester).spans, isNotEmpty);
    c.project.files.writeText("readme.txt", "[Text]\n");
    c.open("readme.txt");
    await tester.pumpAndSettle();
    expect(shown(tester).spans, isEmpty);
  });
}
