import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  testWidgets("the dock shows one panel at a time, for what applies", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("notes.txt");
    await tester.pumpAndSettle();
    expect(toolButton("Outline"), findsNothing);
    expect(toolButton("Layers"), findsNothing);
    c.open("scripts/main.m");
    await tester.pumpAndSettle();
    await tester.tap(toolButton("Outline"));
    await tester.pumpAndSettle();
    expect(find.text("System.onScriptLoaded"), findsOneWidget);
    await tester.tap(toolButton("Cursors"));
    await tester.pumpAndSettle();
    expect(find.text("System.onScriptLoaded"), findsNothing);
    expect(find.text("New cursor"), findsOneWidget);
    // Its own button closes it.
    await tester.tap(toolButton("Cursors"));
    await tester.pumpAndSettle();
    expect(find.text("New cursor"), findsNothing);
  });

  testWidgets("the bottom panel collapses to its tabs", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    expect(find.text("No problems"), findsOneWidget);
    await tester.tap(find.byTooltip("Hide the panel"));
    await tester.pumpAndSettle();
    expect(find.text("No problems"), findsNothing);
    // Picking a tab opens it again.
    await showConsole(tester);
    expect(find.text("Nothing reported yet"), findsOneWidget);
  });

  testWidgets("a picture can be fitted to the room it has", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    );
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("volume.bmp");
    await tester.pumpAndSettle();
    expect(find.text("4×"), findsOneWidget);
    await tester.tap(find.byTooltip("Fit"));
    await tester.pumpAndSettle();
    expect(find.text("1×"), findsOneWidget);
  });
}
