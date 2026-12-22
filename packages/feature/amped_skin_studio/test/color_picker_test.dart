import "package:amped_skin_studio/src/generated/skin_studio_localizations.dart";
import "package:amped_skin_studio/src/graphics/color_picker.dart";
import "package:amped_skin_studio/src/graphics/color_swatch.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Future<PaintState> _pump(WidgetTester tester) async {
  final paint = PaintState();
  addTearDown(paint.dispose);
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [SkinStudioLocalizations.delegate],
      home: Scaffold(
        body: SizedBox(
          width: 300,
          height: 600,
          child: ColorPicker(paint: paint, palette: const [0xFF00FF00]),
        ),
      ),
    ),
  );
  return paint;
}

void main() {
  test("used colors are kept, the last first", () {
    final paint = PaintState()
      ..used()
      ..color = 0xFFFF0000
      ..used()
      ..used();
    addTearDown(paint.dispose);
    expect(paint.recent, [0xFFFF0000, 0xFF000000]);
    expect(paint.previous, 0xFF000000);
  });

  testWidgets("the wheel picks by hue and saturation", (tester) async {
    final paint = await _pump(tester);
    paint.color = 0xFFFFFFFF;
    await tester.pump();
    final box = tester.getRect(find.byType(ColorWheel));
    // The right edge of the wheel is full red.
    await tester.tapAt(Offset(box.center.dx + 119, box.center.dy));
    await tester.pump();
    expect((paint.color >> 16) & 0xFF, 0xFF);
    expect(paint.color & 0xFF, lessThan(8));
  });

  testWidgets("a color is typed, slid to and taken from swatches", (
    tester,
  ) async {
    final paint = await _pump(tester);
    await tester.enterText(find.byType(EditableText), "336699");
    expect(paint.color, 0xFF336699);
    await tester.tap(find.text("RGB"));
    await tester.pump();
    expect(find.text("Red: 51"), findsOneWidget);
    for (final mode in ["HSL", "HSV"]) {
      await tester.tap(find.text(mode));
      await tester.pump();
      expect(find.textContaining("Hue: 210"), findsOneWidget);
    }
    await tester.tap(find.text("Swatches"));
    await tester.pump();
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is PaintSwatch && w.color == 0xFF00FF00,
      ),
    );
    await tester.pump();
    expect(paint.color, 0xFF00FF00);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is PaintSwatch && w.label == "Previous color",
      ),
    );
    await tester.pump();
    expect(paint.color, paint.previous);
  });
}
