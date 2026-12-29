import "package:amped_shared_ui/design.dart" show StudioSlider;
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/color_picker.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:amped_skin_studio/src/graphics/layer_style.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Future<BitmapDocument> _panel(WidgetTester tester) async {
  LayerStyle.copied = null;
  final doc = BitmapDocument.filled(8, 8, 0xFFFFFFFF, isPng: true)
    ..addLayer("a")
    ..addLayer("b")
    ..active = 1;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
      home: Scaffold(
        body: SizedBox(
          width: 300,
          child: StatefulBuilder(
            builder: (context, setState) =>
                LayerPanel(document: doc, onChange: (run) => setState(run)),
          ),
        ),
      ),
    ),
  );
  return doc;
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byTooltip("Layer style"));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets("an effect is chosen, previewed and kept as one step", (
    tester,
  ) async {
    final doc = await _panel(tester);
    await _open(tester);
    await tester.tap(find.text("Drop shadow").first);
    await tester.pumpAndSettle();
    expect(
      doc.layers[1].style!.effects.keys,
      [EffectKind.dropShadow],
      reason: "seen while choosing",
    );
    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    expect(doc.layers[1].style!.shown.single.kind, EffectKind.dropShadow);
    doc.undo();
    expect(doc.layers[1].style, isNull);
  });

  testWidgets("cancel leaves the layer as it was", (tester) async {
    final doc = await _panel(tester);
    await _open(tester);
    await tester.tap(find.text("Stroke"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();
    expect(doc.layers[1].style, isNull);
    doc.undo();
    expect(doc.layers, hasLength(2), reason: "no step for the style");
  });

  testWidgets("a styled layer lists its effects, each shown, hidden and "
      "dropped on the bin", (tester) async {
    final doc = await _panel(tester);
    doc.setStyle(
      LayerStyle({
        for (final kind in [EffectKind.stroke, EffectKind.dropShadow])
          kind: LayerEffect.of(kind),
      }),
    );
    await _open(tester);
    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    expect(find.text("Effects"), findsOneWidget);
    await tester.tap(find.byTooltip("Hide Drop shadow"));
    await tester.pumpAndSettle();
    expect(doc.layers[1].style!.shown.map((e) => e.kind), [EffectKind.stroke]);
    await tester.tap(find.byTooltip("Hide all effects"));
    await tester.pumpAndSettle();
    expect(doc.layers[1].style!.shown, isEmpty);
    final drag = await tester.startGesture(
      tester.getCenter(find.text("Stroke")),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await drag.moveTo(tester.getCenter(find.byTooltip("Remove layer")));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(doc.layers[1].style!.effects.keys, [EffectKind.dropShadow]);
    expect(doc.layers, hasLength(3));
    await tester.tap(find.byTooltip("Collapse effects"));
    await tester.pumpAndSettle();
    expect(find.text("Effects"), findsNothing);
  });

  testWidgets("every effect has its settings", (tester) async {
    tester.view.physicalSize = const Size(1600, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final doc = await _panel(tester);
    await _open(tester);
    for (final (name, kind) in [
      ("Bevel and emboss", EffectKind.bevel),
      ("Stroke", EffectKind.stroke),
      ("Inner shadow", EffectKind.innerShadow),
      ("Inner glow", EffectKind.innerGlow),
      ("Satin", EffectKind.satin),
      ("Color overlay", EffectKind.colorOverlay),
      ("Gradient overlay", EffectKind.gradientOverlay),
      ("Outer glow", EffectKind.outerGlow),
      ("Drop shadow", EffectKind.dropShadow),
    ]) {
      await tester.tap(find.text(name).first);
      await tester.pumpAndSettle();
      final sliders = find.descendant(
        of: find.byType(Dialog).evaluate().isEmpty
            ? find.byType(SingleChildScrollView).last
            : find.byType(Dialog),
        matching: find.byType(StudioSlider),
      );
      for (var i = 0; i < sliders.evaluate().length; i++) {
        await tester.drag(sliders.at(i), const Offset(30, 0));
        await tester.pump();
      }
      expect(doc.layers[1].style!.effects[kind]!.enabled, isTrue);
    }
    // A color is chosen beside its swatch, and an effect turned off again.
    await tester.tap(find.bySemanticsLabel(RegExp("^Color #")));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(ColorPicker),
            matching: find.byType(EditableText),
          )
          .first,
      "#336699",
    );
    await tester.tapAt(const Offset(5, 1700));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Turn off Drop shadow"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    final style = doc.layers[1].style!;
    expect(style.effects[EffectKind.dropShadow]!.color, 0xFF336699);
    expect(style.effects[EffectKind.dropShadow]!.enabled, isFalse);
  });

  testWidgets("a style is copied, pasted and cleared from a layer's menu", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final doc = await _panel(tester);
    doc.setStyle(
      LayerStyle({EffectKind.stroke: LayerEffect.of(EffectKind.stroke)}),
    );
    await _open(tester);
    await tester.tap(find.text("OK"));
    await tester.pumpAndSettle();
    Future<void> menu(String layer, String line) async {
      await tester.tap(find.text(layer), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text(line).last);
      await tester.pumpAndSettle();
    }

    await menu("a", "Copy layer style");
    await menu("b", "Paste layer style");
    expect(doc.layers[2].style, doc.layers[1].style);
    await menu("b", "Clear layer style");
    expect(doc.layers[2].style, isNull);
    await menu("b", "Create clipping mask");
    expect(doc.layers[2].clipped, isTrue);
    await menu("b", "Layer style...");
    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();
    expect(doc.layers[2].style, isNull);
  });
}
