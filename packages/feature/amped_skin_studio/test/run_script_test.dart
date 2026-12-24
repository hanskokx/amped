import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  testWidgets("a script is run and stopped from above it", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.modern, "Sample")
        ..files.writeText(
          "scripts/a.m",
          "#include <lib/std.mi>\n\nSystem.onScriptLoaded() {\n}\n",
        ),
    )..open("scripts/a.m");
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.pumpAndSettle();

    await tester.tap(find.text("Run"));
    await tester.pumpAndSettle();
    expect(c.running, isTrue);
    expect(
      host.runs.single.files.readText("skin.xml"),
      contains('<script file="scripts/a.maki"/>'),
    );
    expect(find.textContaining("Running a.m"), findsOneWidget);

    await tester.tap(find.text("Stop"));
    await tester.pumpAndSettle();
    expect(c.running, isFalse);
    expect(host.runStops, 1);
  });

  testWidgets("a script with an error is not run", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.modern, "Sample")
        ..files.writeText("scripts/a.m", "System.onScriptLoaded() {"),
    )..open("scripts/a.m");
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.pumpAndSettle();

    await tester.tap(find.text("Run"));
    await tester.pumpAndSettle();
    expect(c.running, isFalse);
    expect(host.runs, isEmpty);
  });
}
