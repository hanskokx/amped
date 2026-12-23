import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  testWidgets("a skin.xml pasted twice is listed as broken", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.modern, "Sample"),
    )..open("skin.xml");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    expect(find.text("No problems"), findsOneWidget);

    c.setText("skin.xml", "${c.textOf("skin.xml")}${c.textOf("skin.xml")}");
    await tester.pumpAndSettle();

    expect(find.text("No problems"), findsNothing);
    expect(find.textContaining("only be at the start"), findsOneWidget);
    expect(find.textContaining("second outermost element"), findsOneWidget);
    expect(c.check(), greaterThan(0));
  });
}
