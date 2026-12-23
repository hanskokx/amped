import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  testWidgets("the view menu groups what is shown and the panels", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("cbuttons.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("View"));
    await tester.pumpAndSettle();
    expect(find.text("Show"), findsOneWidget);
    expect(find.text("Panels"), findsOneWidget);
    await tester.tap(find.text("Pixel grid"));
    await tester.pumpAndSettle();
    expect(find.text("Show"), findsNothing);
  });
}
