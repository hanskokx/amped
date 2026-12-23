import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/layer_art.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/graphics/properties_panel.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

void main() {
  testWidgets("a selected shape's numbers are shown and typed over", (
    tester,
  ) async {
    final c = SkinStudioController(
      SkinProject.blank(SkinKind.classic, "Sample"),
    )..open("cbuttons.bmp");
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final document = c.bitmapFor("cbuttons.bmp")!;
    // Nothing to show for a picture's pixels.
    expect(find.byType(PropertiesPanel), findsNothing);
    document.addArt(
      ShapeArt.box(
        ShapeKind.rectangle,
        const Rect.fromLTWH(2, 3, 20, 10),
        stroke: 0xFF000000,
      ),
    );
    c.commit("cbuttons.bmp");
    await tester.pumpAndSettle();

    Finder field(String label) => find.descendant(
      of: find.byType(PropertiesPanel),
      matching: find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == label,
      ),
    );
    Future<void> type(String label, String value) async {
      await tester.ensureVisible(field(label));
      await tester.pumpAndSettle();
      await tester.enterText(field(label), value);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    ShapeArt shape() => document.art! as ShapeArt;
    await type("Width", "30");
    expect(shape().box.width, 30);
    await type("X", "5");
    expect(shape().box.left, 5);
    await type("Rotation", "90");
    expect(shape().box.width, closeTo(30, 0.001));
    expect(shape().bounds.height, closeTo(30, 0.001));
    await type("Corner 2 radius", "4");
    expect(shape().radii, [0, 4, 0, 0]);
    await type("Fill", "ff0000");
    expect(shape().fill, 0xFFFF0000);
    // What is no color is not taken.
    await type("Fill", "abc");
    expect(shape().fill, 0xFFFF0000);
  });
}
