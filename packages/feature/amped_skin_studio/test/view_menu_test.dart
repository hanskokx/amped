import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  testWidgets("View holds what is shown, and Window the panels", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("cbuttons.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    await tester.tap(menuName("View"));
    await tester.pumpAndSettle();
    expect(menuLine("Pixel grid"), findsOneWidget);
    expect(find.text("Panels"), findsNothing);
    await tester.tap(menuLine("Pixel grid"));
    await tester.pumpAndSettle();
    expect(find.text("Pixel grid"), findsNothing);
    await tester.tap(menuName("Window"));
    await tester.pumpAndSettle();
    expect(menuLine("Layers"), findsOneWidget);
  });
}
