import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  studioTest("the editor offers what a preset's language knows", (
    tester,
  ) async {
    final controller = StudioController(
      backend: FakeBackend(
        initial: StudioDocument(
          source:
              'amped-preset 1\nname: Alpha\ntoggle glow "Glow" = on\n'
              "[shape s]\npoints: 4\n",
          label: "alpha.ampvis",
        ),
      ),
    );
    addTearDown(controller.dispose);
    await pumpStudio(tester, controller);
    final assist = tester.widget<CodeEditor>(find.byType(CodeEditor)).assist;
    final text = controller.active!.document.text;
    final typed = text.indexOf("points") + 3;

    final found = assist.completions!(typed, asked: false)!;
    expect([for (final c in found.items) c.label], ["points"]);
    expect(assist.completions!(0, asked: true), isNull);
    expect(
      assist.hover!(text.indexOf("glow") + 1)!.docs,
      startsWith("toggle glow"),
    );
    expect(assist.signature!(0), isNull);
    assist.goToDefinition!(text.indexOf("glow") + 1);
    await tester.pump();
    expect(
      controller.active!.document.code.selection.baseOffset,
      text.indexOf("glow"),
    );
  });
}
