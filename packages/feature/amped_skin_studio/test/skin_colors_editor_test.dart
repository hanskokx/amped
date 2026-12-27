import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/color_picker.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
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

const pledit =
    "[Text]\n"
    "Normal=#4FD1C5\n"
    "Current=#E6EAF0\n"
    "NormalBG=#0F1216\n"
    "SelectedBG=#2E5C67\n"
    "Font=Arial\n";

Finder swatch(int line) => find.byKey(ValueKey(("swatch", line)));

Finder get hexField => find.descendant(
  of: find.byType(ColorPicker),
  matching: find.byWidgetPredicate(
    (w) => w is AmpedTextField && w.semanticLabel == "Hex color",
  ),
);

Future<void> pick(WidgetTester tester, String hex) async {
  await tester.enterText(
    find.descendant(of: hexField, matching: find.byType(EditableText)),
    hex,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets("a swatch stands beside each line that sets a color", (
    tester,
  ) async {
    final c = await openText(tester, "pledit.txt", pledit);
    for (var line = 1; line <= 6; line++) {
      expect(
        swatch(line),
        line >= 2 && line <= 5 ? findsOneWidget : findsNothing,
        reason: "line $line",
      );
    }
    c.project.files.writeText("viscolor.txt", "// colors\n1,2,3\n");
    c.open("viscolor.txt");
    await tester.pumpAndSettle();
    expect(swatch(1), findsNothing);
    expect(swatch(2), findsOneWidget);
    c.project.files.writeText("readme.txt", pledit);
    c.open("readme.txt");
    await tester.pumpAndSettle();
    expect(swatch(2), findsNothing);
  });

  testWidgets("a color picked for a swatch is written to its line, and can "
      "be undone", (tester) async {
    final c = await openText(tester, "pledit.txt", pledit);
    final brush = c.paint.color;
    // Straight to the swatch, with the text never clicked, once it has been
    // open long enough for the undo history to have taken it.
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(swatch(2));
    await tester.pumpAndSettle();
    expect(find.byType(ColorPicker), findsOneWidget);
    await pick(tester, "FF0000");
    final red = pledit.replaceFirst("#4FD1C5", "#FF0000");
    expect(shown(tester).text, red);
    expect(c.textOf("pledit.txt"), red);
    expect(c.paint.color, brush);
    await tester.pump(const Duration(seconds: 1));
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(find.byType(ColorPicker), findsNothing);

    await tester.tap(codeField);
    await tester.pump(const Duration(seconds: 1));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(shown(tester).text, pledit);
    expect(c.textOf("pledit.txt"), pledit);
  });

  testWidgets("pointing at a section says what it is for", (tester) async {
    await openText(tester, "pledit.txt", pledit);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(
      tester.getTopLeft(find.byType(EditableText)) + const Offset(8, 8),
    );
    await tester.pump();
    expect(find.textContaining("font of the playlist"), findsOneWidget);
  });

  testWidgets("pointing at a visualization color says what it colors", (
    tester,
  ) async {
    await openText(tester, "viscolor.txt", "0,0,0\n" * 24);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    final first =
        tester.getTopLeft(find.byType(EditableText)) + const Offset(8, 8);
    // Each row of text is as tall as the step between two line numbers.
    final row = tester.getCenter(swatch(2)).dy - tester.getCenter(swatch(1)).dy;
    for (final (line, said) in const [
      (1, "Color 1: the background"),
      (3, "row 1 of 16"),
      (18, "row 16 of 16"),
      (19, "step 1 of 5"),
      (2, "Color 2: the grid"),
    ]) {
      await mouse.moveTo(first + Offset(0, row * (line - 1)));
      await tester.pump();
      expect(find.textContaining(said), findsOneWidget, reason: "line $line");
    }
  });

  testWidgets("the popup has the kept swatches, and keeps what is added", (
    tester,
  ) async {
    final c = await openText(tester, "pledit.txt", pledit);
    c.paint.addSwatch(0xFF123456);
    await tester.tap(swatch(2));
    await tester.pumpAndSettle();
    final popup = tester.widget<ColorPicker>(find.byType(ColorPicker)).paint;
    expect(popup.swatches, [0xFF123456]);
    popup.addSwatch(0xFF654321);
    await tester.pumpAndSettle();
    expect(c.paint.swatches, [0xFF123456, 0xFF654321]);
    // Keeping a color is no pick: the file's spelling stays.
    expect(c.textOf("pledit.txt"), pledit);
  });

  testWidgets("a pick goes nowhere once its line sets no color", (
    tester,
  ) async {
    await openText(tester, "pledit.txt", pledit);
    await tester.tap(swatch(2));
    await tester.pumpAndSettle();
    shown(tester).text = "[Text]\nFont=Arial\n";
    await tester.pumpAndSettle();
    await pick(tester, "FF0000");
    expect(shown(tester).text, "[Text]\nFont=Arial\n");
  });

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
