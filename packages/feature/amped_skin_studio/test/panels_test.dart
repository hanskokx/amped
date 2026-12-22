import "package:amped_maki/amped_maki_core.dart";
import "package:amped_skin_studio/src/editor/maki_code_controller.dart";
import "package:amped_skin_studio/src/generated/skin_studio_localizations.dart";
import "package:amped_skin_studio/src/panels/problems_panel.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("a warning has its label and a tap on a problem reports it", (
    tester,
  ) async {
    const warning = MakiDiagnostic(
      severity: MakiSeverity.warning,
      message: "unused",
      path: "scripts/a.m",
      line: 3,
    );
    (String, int, int)? went;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [SkinStudioLocalizations.delegate],
        home: Scaffold(
          body: ProblemsPanel(
            problems: const [warning],
            onGoTo: (path, line, column) => went = (path, line, column),
          ),
        ),
      ),
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.warning_amber)).semanticLabel,
      "Warning",
    );
    expect(find.text("a.m, line 3"), findsOneWidget);
    await tester.tap(find.text("unused"));
    expect(went, ("scripts/a.m", 3, 1));
  });

  test("offsetOf finds a line and column, or nothing past the end", () {
    final c = MakiCodeController(text: "ab\ncd");
    addTearDown(c.dispose);
    expect(c.offsetOf(1, 2), 1);
    expect(c.offsetOf(2, 1), 3);
    expect(c.offsetOf(3, 1), isNull);
    expect(c.offsetOf(2, 99), isNull);
  });

  test("setting the same problems again changes nothing", () {
    final c = MakiCodeController(text: "x");
    addTearDown(c.dispose);
    var changes = 0;
    c.addListener(() => changes++);
    const problems = [
      MakiDiagnostic(severity: MakiSeverity.error, message: "e"),
    ];
    c.problems = problems;
    c.problems = problems;
    expect(changes, 1);
  });
}
