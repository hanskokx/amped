import "package:amped_shared_ui/design.dart" show ColorWheel, parseColor;
import "package:amped_skin_studio/src/generated/skin_studio_localizations.dart";
import "package:amped_skin_studio/src/graphics/color_picker.dart";
import "package:amped_skin_studio/src/graphics/color_swatch.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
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
    await tester.tapAt(Offset(box.center.dx + 89, box.center.dy));
    await tester.pump();
    expect((paint.color >> 16) & 0xFF, 0xFF);
    expect(paint.color & 0xFF, lessThan(8));
  });

  testWidgets("the sliders show the color they make, beside the one before", (
    tester,
  ) async {
    final paint = await _pump(tester);
    paint.color = 0xFF336699;
    final preview = find.byKey(const ValueKey("color preview"));
    await tester.pump();
    expect(preview, findsNothing, reason: "the wheel shows it itself");
    for (final mode in ["RGB", "HSL", "HSV"]) {
      await tester.tap(find.text(mode));
      await tester.pump();
      final shown = tester
          .widgetList<ColoredBox>(
            find.descendant(of: preview, matching: find.byType(ColoredBox)),
          )
          .map((box) => box.color.toARGB32());
      expect(shown, [0xFF336699, paint.previous], reason: mode);
      expect(
        tester.getTopLeft(preview).dy,
        greaterThan(tester.getBottomLeft(find.text(mode)).dy),
      );
    }
  });

  testWidgets("a color is typed, slid to and taken from swatches", (
    tester,
  ) async {
    final paint = await _pump(tester);
    await tester.enterText(find.byType(EditableText).first, "#336699");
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
  test("colors are read however they are written", () {
    for (final text in ["#1a2b3c", "1A2B3C", "rgb(26, 43, 60)"]) {
      expect(parseColor(text), 0xFF1A2B3C, reason: text);
    }
    expect(parseColor("#abc"), 0xFFAABBCC);
    expect(parseColor("hsl(0, 100%, 50%)"), 0xFFFF0000);
    expect(parseColor("transparent"), 0);
    for (final text in ["", "red", "rgb(300, 0, 0)", "hsl(0, 101%, 0%)"]) {
      expect(parseColor(text), isNull, reason: text);
    }
  });

  testWidgets("each part has a number to type, and the color copies", (
    tester,
  ) async {
    final paint = await _pump(tester);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == "Clipboard.setData") {
          copied = (call.arguments as Map)["text"] as String;
        }
        return call.method == "Clipboard.getData"
            ? {"text": "rgb(1, 2, 3)"}
            : null;
      },
    );
    await tester.tap(find.text("RGB"));
    await tester.pump();
    await tester.enterText(find.byType(EditableText).at(1), "200");
    await tester.pump();
    expect(paint.color, 0xFFC80000);
    await tester.enterText(find.byType(EditableText).at(1), "999");
    expect(paint.color, 0xFFC80000);
    await tester.tap(find.byTooltip("Copy the color"));
    expect(copied, "#c80000");
    await tester.tap(find.byTooltip("Paste a color"));
    await tester.pump();
    expect(paint.color, 0xFF010203);
    expect(find.text("Red: 1"), findsOneWidget);
  });

  testWidgets("swatches are kept and removed, and transparent is picked", (
    tester,
  ) async {
    final store = MemoryKeyValueStore();
    final paint = await _pump(tester)
      ..keepIn(store);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is PaintSwatch && w.label == "Transparent",
      ),
    );
    await tester.pump();
    expect(paint.color, 0);
    await tester.tap(find.text("Swatches"));
    await tester.pump();
    await tester.tap(find.byTooltip("Add to my swatches"));
    await tester.pump();
    expect(paint.swatches, [0]);

    // From the menu of a color of the picture.
    Finder swatch(int color) => find.byWidgetPredicate(
      (w) => w is PaintSwatch && w.color == color && w.onMenu != null,
    );
    await tester.tap(swatch(0xFF00FF00), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Add to my swatches").last);
    await tester.pumpAndSettle();
    expect(paint.swatches, [0, 0xFF00FF00]);
    final kept = PaintState()..keepIn(store);
    addTearDown(kept.dispose);
    expect(kept.swatches, [0, 0xFF00FF00]);

    // By Alt-click, and from its menu.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.tap(swatch(0).first);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pump();
    expect(paint.swatches, [0xFF00FF00]);
    await tester.longPress(swatch(0xFF00FF00).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Remove swatch"));
    await tester.pumpAndSettle();
    expect(paint.swatches, isEmpty);
  });
}
