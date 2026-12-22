import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/bitmap_editor.dart";
import "package:amped_skin_studio/src/graphics/color_picker.dart";
import "package:amped_skin_studio/src/graphics/dot_grid_handle.dart";
import "package:amped_skin_studio/src/graphics/drawing_surface.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:amped_skin_studio/src/graphics/paint_state.dart";
import "package:amped_skin_studio/src/graphics/picture_preview.dart";
import "package:amped_studio_ui/amped_studio_ui.dart" show StudioTabs;
import "package:archive/archive.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

SkinStudioController _classic() => SkinStudioController(
  SkinProject.blank(SkinKind.classic, "Sample"),
)..open("volume.bmp");

Finder get _canvas => find.descendant(
  of: find.byType(BitmapEditor),
  matching: find.byWidgetPredicate(
    (w) => w is Listener && w.child is CustomPaint,
  ),
);

void main() {
  test("hidden layers are left out of an export, and opacity applies", () {
    final c = _classic();
    addTearDown(c.dispose);
    final doc = c.bitmapFor("volume.bmp")!
      ..fill(0, 0, 0xFF000000)
      ..addLayer("half")
      ..fill(0, 0, 0xFFFFFFFF)
      ..setOpacity(0.5)
      ..addLayer("hidden")
      ..fill(0, 0, 0xFFFF0000)
      ..showLayer(2, visible: false);
    c.commit("volume.bmp");
    final file = ZipDecoder()
        .decodeBytes(c.project.exportArchive())
        .files
        .firstWhere((f) => f.name.toLowerCase().endsWith("volume.bmp"));
    final out = BitmapDocument.decode("volume.bmp", file.content)!;
    expect(out.pixel(0, 0), 0xFF808080);
    expect(doc.layers, hasLength(3));
  });

  test("each shape is outlined or filled in its box", () {
    int drawn(ShapeKind kind, {bool filled = false}) {
      final doc = BitmapDocument.filled(20, 20, 0, isPng: true)
        ..shape(kind, 2, 2, 17, 17, 0xFFFFFFFF, filled: filled);
      expect(doc.pixel(0, 0), 0);
      var count = 0;
      for (var y = 0; y < 20; y++) {
        for (var x = 0; x < 20; x++) {
          if (doc.pixel(x, y) != 0) count++;
        }
      }
      return count;
    }

    expect(drawn(ShapeKind.rectangle), 60);
    expect(drawn(ShapeKind.rectangle, filled: true), 256);
    for (final kind in ShapeKind.values.skip(1)) {
      expect(drawn(kind, filled: true), inInclusiveRange(100, 255));
      expect(drawn(kind), lessThan(drawn(kind, filled: true)));
    }
  });

  test("the colors swap and reset", () {
    final paint = PaintState()
      ..color = 0xFF102030
      ..editingBackground = true
      ..edited = 0xFF405060;
    addTearDown(paint.dispose);
    expect(paint.background, 0xFF405060);
    paint.swap();
    expect((paint.color, paint.background), (0xFF405060, 0xFF102030));
    paint.reset();
    expect((paint.color, paint.background), (0xFF000000, 0xFFFFFFFF));
  });

  testWidgets("X and D change colors, and a long press picks a shape", (
    tester,
  ) async {
    final c = _classic();
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    expect(c.paint.color, 0xFFFFFFFF);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    expect(c.paint.color, 0xFF000000);
    await tester.longPress(toolButton("Rectangle"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Ellipse"));
    await tester.pumpAndSettle();
    expect(c.paint.shape, ShapeKind.ellipse);
    expect(toolButton("Ellipse"), findsOneWidget);
    await tester.tap(toolButton("Ellipse"), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text("Filled"));
    await tester.pumpAndSettle();
    expect(c.paint.filled, isTrue);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.dragFrom(
      tester.getTopLeft(_canvas.first) + const Offset(2, 2),
      const Offset(40, 20),
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(c.isDirty("volume.bmp"), isTrue);
  });

  testWidgets("the docked color panel shows the whole picker", (tester) async {
    final c = _classic();
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    final picker = tester.getRect(find.byType(ColorPicker));
    for (final part in [
      find.byType(ColorWheel),
      find.descendant(
        of: find.byType(ColorPicker),
        matching: find.byType(EditableText),
      ),
      find.text("Brightness: 0"),
    ]) {
      expect(picker.expandToInclude(tester.getRect(part)), picker);
    }
    // Choosing on the wheel of a black color gives a color.
    await tester.tapAt(
      tester.getCenter(find.byType(ColorWheel)) + const Offset(30, 0),
    );
    await tester.pumpAndSettle();
    expect(c.paint.color, isNot(0xFF000000));
    expect(
      find.descendant(
        of: find.byType(ColorPicker),
        matching: find.byType(StudioTabs),
      ),
      findsOneWidget,
    );
  });

  testWidgets("layers are dragged, hidden and faded", (tester) async {
    final c = _classic();
    addTearDown(c.dispose);
    final doc = c.bitmapFor("volume.bmp")!..addLayer("Top");
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Preview").last);
    await tester.pumpAndSettle();
    expect(find.text("Opacity 100%"), findsOneWidget);
    final top = find.descendant(
      of: find.byType(LayerPanel),
      matching: find.text("Top"),
    );
    final drag = await tester.startGesture(tester.getCenter(top));
    await tester.pump(kPressTimeout);
    for (var i = 0; i < 8; i++) {
      await drag.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(doc.layers.first.name, "Top");
    await tester.tap(find.byTooltip("Hide layer").first);
    await tester.pumpAndSettle();
    expect(find.byTooltip("Show layer"), findsOneWidget);
  });

  testWidgets("the preview shades what is off screen and pans to a tap", (
    tester,
  ) async {
    final c = _classic();
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip("Zoom in"));
      await tester.pumpAndSettle();
    }
    final picture = find.descendant(
      of: find.byType(PicturePreview),
      matching: find.byType(CustomPaint),
    );
    final box = tester.getRect(picture.last);
    final preview = tester.getRect(find.byType(PicturePreview));
    expect(preview.expandToInclude(box), preview);
    ViewportPainter painter() =>
        tester.widget<CustomPaint>(picture.last).foregroundPainter!
            as ViewportPainter;
    expect(painter().zoomed, isTrue);
    final before = painter().visible!;
    await tester.tapAt(box.bottomRight - const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(painter().visible!.top, greaterThan(before.top));
  });

  testWidgets("the drag handle's dots follow its toolbar", (tester) async {
    for (final (toolbar, size) in [
      (Axis.horizontal, const Size(8, 18)),
      (Axis.vertical, const Size(18, 8)),
    ]) {
      await tester.pumpWidget(Center(child: DotGridHandle(toolbar: toolbar)));
      expect(tester.getSize(find.byType(DotGridHandle)), size);
    }
  });

  testWidgets("docked toolbars fill their edge and are gripped by dots", (
    tester,
  ) async {
    final c = _classic();
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.pumpAndSettle();
    expect(find.byType(DotGridHandle), findsNWidgets(3));
    Rect toolbar(String id) => tester.getRect(
      find.byKey(ValueKey("dockable_toolbar_positioned_$id")),
    );
    final surface = tester.getRect(find.byType(DrawingSurface));
    expect(toolbar("actions").width, surface.width);
    expect(toolbar("zoom").width, surface.width);
  });
}
