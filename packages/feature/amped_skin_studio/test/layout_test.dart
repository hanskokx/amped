import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/panels/file_tree.dart";
import "package:amped_skin_studio/src/panels/quick_open.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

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

  testWidgets("a drawing has no problems panel, and the files can be hidden", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    );
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    expect(find.text("No problems"), findsOneWidget);
    c.open("volume.bmp");
    await tester.pumpAndSettle();
    expect(find.text("No problems"), findsNothing);
    // The zoom is at the far end of the bar under the picture.
    final bar = find.byKey(const ValueKey("dockable_toolbar_positioned_zoom"));
    expect(
      tester.getTopRight(find.byTooltip("Fit")).dx,
      greaterThan(tester.getTopRight(bar).dx - 16),
    );
    await tester.tap(find.byTooltip("Hide the files"));
    await tester.pumpAndSettle();
    expect(find.byType(SkinFileTree), findsNothing);
    await tester.tap(find.byTooltip("Show the files"));
    await tester.pumpAndSettle();
    expect(find.byType(SkinFileTree), findsOneWidget);
  });

  testWidgets("the command palette floats, and Escape puts it away", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    final tree = tester.getTopLeft(find.byType(SkinFileTree));
    await openPalette(tester);
    expect(find.byType(TextField), findsWidgets);
    // Nothing under it moves.
    expect(tester.getTopLeft(find.byType(SkinFileTree)), tree);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is QuickPick), findsNothing);
    await openPalette(tester);
    await tester.tapAt(const Offset(5, 895));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is QuickPick), findsNothing);
  });

  testWidgets("a picture can be fitted to the room it has", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    );
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c.open("volume.bmp");
    await tester.pumpAndSettle();
    // A strip too tall for four times its size opens whole.
    expect(find.text("1×"), findsOneWidget);
    await tester.tap(find.byTooltip("Zoom in").first);
    await tester.pumpAndSettle();
    expect(find.text("2×"), findsOneWidget);
    await tester.tap(find.byTooltip("Fit"));
    await tester.pumpAndSettle();
    expect(find.text("1×"), findsOneWidget);
  });
}
