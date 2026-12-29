import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:amped_skin_studio/src/graphics/layer_picks.dart";
import "package:amped_skin_studio/src/graphics/selection.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const int _black = 0xFF000000;
const int _red = 0xFFFF0000;
const int _white = 0xFFFFFFFF;

PixelSelection _left() =>
    PixelSelection.rect(8, 8, const PixelRect(0, 0, 4, 8));

/// White, with a red layer "a" masked to its left half, and "b" above it.
BitmapDocument _doc() => BitmapDocument.filled(8, 8, _white, isPng: true)
  ..addLayer("a")
  ..fill(0, 0, _red)
  ..addMask(from: _left())
  ..addLayer("b");

Future<BitmapDocument> _panel(
  WidgetTester tester, [
  BitmapDocument? made,
]) async {
  final doc = made ?? _doc();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) =>
              LayerPanel(document: doc, onChange: (run) => setState(run)),
        ),
      ),
    ),
  );
  return doc;
}

Finder get _mask => find.bySemanticsLabel("Layer mask").first;

Future<void> _held(
  WidgetTester tester,
  List<LogicalKeyboardKey> keys,
  Finder on,
) async {
  for (final key in keys) {
    await tester.sendKeyDownEvent(key);
  }
  await tester.tap(on);
  for (final key in keys.reversed) {
    await tester.sendKeyUpEvent(key);
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets("the thumbnails pick what is drawn on", (tester) async {
    final doc = await _panel(tester);
    await tester.tap(_mask);
    await tester.pumpAndSettle();
    expect((doc.active, doc.editingMask), (1, true));
    await tester.tap(find.bySemanticsLabel("Layer pixels").at(1));
    await tester.pumpAndSettle();
    expect((doc.active, doc.editingMask), (1, false));
  });

  testWidgets("Shift turns a mask off and Alt shows it alone", (tester) async {
    final doc = await _panel(tester);
    await _held(tester, [LogicalKeyboardKey.shiftLeft], _mask);
    expect(doc.layers[1].mask!.enabled, isFalse);
    await _held(tester, [LogicalKeyboardKey.shiftLeft], _mask);
    expect(doc.layers[1].mask!.enabled, isTrue);
    await _held(tester, [LogicalKeyboardKey.altLeft], _mask);
    expect(doc.picks.view, MaskView.mask);
    expect(doc.shown(6, 6), _black);
    await _held(tester, [LogicalKeyboardKey.altLeft], _mask);
    expect(doc.picks.view, MaskView.picture);
  });

  testWidgets("Ctrl asks for the mask as a selection", (tester) async {
    final doc = await _panel(tester);
    await _held(tester, [LogicalKeyboardKey.controlLeft], _mask);
    final request = doc.picks.takeRequest()!;
    expect(request.selection!.bounds, const PixelRect(0, 0, 4, 8));
    expect((request.add, request.remove), (false, false));
    await _held(tester, [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.altLeft,
    ], _mask);
    expect(doc.picks.takeRequest()!.remove, isTrue);
  });

  testWidgets("the chain links and unlinks", (tester) async {
    final doc = await _panel(tester);
    await tester.tap(find.byTooltip("Unlink the mask"));
    await tester.pumpAndSettle();
    expect(doc.layers[1].mask!.linked, isFalse);
    await tester.tap(find.byTooltip("Link the mask"));
    await tester.pumpAndSettle();
    expect(doc.layers[1].mask!.linked, isTrue);
  });

  testWidgets("a mask is dragged to another layer", (tester) async {
    final doc = await _panel(tester);
    final to = tester.getCenter(find.text("b"));
    final drag = await tester.startGesture(tester.getCenter(_mask));
    await tester.pump(const Duration(milliseconds: 50));
    await drag.moveTo(to);
    await tester.pump(const Duration(milliseconds: 50));
    await drag.up();
    await tester.pumpAndSettle();
    expect(doc.layers[1].mask, isNull);
    expect(doc.layers[2].mask, isNotNull);
  });

  testWidgets(
    "the mask button reveals what is selected, or with Alt hides it",
    (
      tester,
    ) async {
      final doc = _doc()..picks.selection = _left();
      await _panel(tester, doc);
      await _held(
        tester,
        [LogicalKeyboardKey.altLeft],
        find.byTooltip("Add a layer mask"),
      );
      final mask = doc.layers[2].mask!.pixels;
      expect((mask[0], mask[7]), (_black, _white));
    },
  );

  testWidgets("a group's mask shows on its heading", (tester) async {
    final doc = _doc()..groupLayers([1, 2], "G");
    final id = doc.layers[1].group!.id;
    doc.addMask(group: id);
    await _panel(tester, doc);
    doc.editingMask = false;
    await tester.tap(find.bySemanticsLabel("Group mask"));
    await tester.pumpAndSettle();
    expect(doc.editingGroupMask, id);
  });

  testWidgets("the Layer menu makes, turns off and clips", (tester) async {
    final c = SkinStudioController(sampleProject(), unsaved: true);
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    c
      ..createFile("art.png", size: (16, 16))
      ..open("art.png");
    await tester.pumpAndSettle();
    final doc = c.bitmapFor("art.png")!;
    await pickMenu(tester, "Layer", ["New layer"]);
    await pickMenu(tester, "Layer", ["Layer mask", "Hide all"]);
    expect(doc.layers[1].mask!.pixels[0], _black);
    await pickMenu(tester, "Layer", ["Layer mask", "Enabled"]);
    expect(doc.layers[1].mask!.enabled, isFalse);
    await pickMenu(tester, "Layer", ["Create clipping mask"]);
    expect(doc.layers[1].clipped, isTrue);
    await pickMenu(tester, "Layer", ["Release clipping mask"]);
    expect(doc.layers[1].clipped, isFalse);
  });
}
