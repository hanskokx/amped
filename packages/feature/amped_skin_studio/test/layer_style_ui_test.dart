import "package:amped_skin_studio/amped_skin_studio.dart";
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
}
