import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/adjustments.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _red = 0xFFFF0000;

void main() {
  test("hue, saturation and lightness move a color", () {
    expect(shiftColor(_red), _red);
    expect(shiftColor(_red, hue: 120), 0xFF00FF00);
    expect(shiftColor(_red, saturation: -1), 0xFF808080);
    expect(shiftColor(_red, lightness: 1), 0xFFFFFFFF);
    expect(shiftColor(_red, lightness: -1), 0xFF000000);
    expect(shiftColor(0x80808080, saturation: 1), 0x80808080);
    expect(colorsMatch(_red, 0xFFFA0502, 5), isTrue);
    expect(colorsMatch(_red, 0xFFFA0502, 4), isFalse);
  });

  testWidgets("an adjustment is previewed, kept or dropped", (tester) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("cbuttons.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final doc = c.bitmapFor("cbuttons.bmp")!;
    doc
      ..beginStep()
      ..setPixel(0, 0, _red);
    c.commit("cbuttons.bmp");
    await tester.pumpAndSettle();

    Future<void> open(String item) async {
      await tester.tap(find.byTooltip("Adjustments"));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
    }

    Future<void> slide(int slider) async {
      await tester.drag(
        find.byKey(ValueKey(("adjust", slider))),
        const Offset(300, 0),
      );
      await tester.pumpAndSettle();
    }

    await open("Hue and saturation");
    await slide(2);
    expect(doc.pixel(0, 0), 0xFFFFFFFF);
    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();
    expect(doc.pixel(0, 0), _red);

    await open("Hue and saturation");
    await slide(2);
    await tester.tap(find.text("Apply"));
    await tester.pumpAndSettle();
    expect(doc.pixel(0, 0), 0xFFFFFFFF);
    doc.undo();
    expect(doc.pixel(0, 0), _red);

    c.paint
      ..color = _red
      ..background = 0xFF0000FF;
    await open("Replace color");
    await tester.tap(find.text("Apply"));
    await tester.pumpAndSettle();
    expect(doc.pixel(0, 0), 0xFF0000FF);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsWidgets);
    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();
  });
}
