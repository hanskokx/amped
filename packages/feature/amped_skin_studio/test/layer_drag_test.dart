import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

/// Layers "Background", "a", "b" and "c", from the bottom.
BitmapDocument _doc() => BitmapDocument.filled(8, 8, 0xFFFFFFFF, isPng: true)
  ..addLayer("a")
  ..addLayer("b")
  ..addLayer("c");

List<String> _names(BitmapDocument doc) => [
  for (final layer in doc.layers) layer.name,
];

List<String?> _groups(BitmapDocument doc) => [
  for (final layer in doc.layers) layer.group?.name,
];

Future<BitmapDocument> _panel(WidgetTester tester, BitmapDocument doc) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
      home: Scaffold(
        body: SizedBox(
          width: 400,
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

/// Drags the row named [name] to [to].
Future<void> _drag(WidgetTester tester, String name, Offset to) async {
  final drag = await tester.startGesture(
    tester.getCenter(find.text(name).first),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await drag.moveTo(to);
  await tester.pump();
  await drag.up();
  await tester.pumpAndSettle();
}

/// The middle of the upper or lower half of the row named [name].
Offset _half(WidgetTester tester, String name, {required bool upper}) =>
    tester.getCenter(find.text(name).first) + Offset(0, upper ? -10 : 10);

Offset _button(WidgetTester tester, String tooltip) =>
    tester.getCenter(find.byTooltip(tooltip));

void main() {
  testWidgets("a layer is dragged above or below another", (tester) async {
    final doc = await _panel(tester, _doc());
    await _drag(tester, "a", _half(tester, "c", upper: true));
    expect(_names(doc), ["", "b", "c", "a"]);
    await _drag(tester, "a", _half(tester, "b", upper: false));
    expect(_names(doc), ["", "a", "b", "c"]);
  });

  testWidgets("a layer dropped on the bin is deleted", (tester) async {
    final doc = await _panel(tester, _doc());
    await _drag(tester, "a", _button(tester, "Remove layer"));
    expect(_names(doc), ["", "b", "c"]);
    doc.undo();
    expect(_names(doc), ["", "a", "b", "c"], reason: "one step");
  });

  testWidgets("layers picked together are dragged together", (tester) async {
    final doc = await _panel(tester, _doc());
    await tester.tap(find.text("a"));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tap(find.text("b"));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    await _drag(tester, "a", _button(tester, "Remove layer"));
    expect(_names(doc), ["", "c"]);
  });

  testWidgets("a layer dropped on the new layer button is copied", (
    tester,
  ) async {
    final doc = await _panel(tester, _doc());
    await _drag(tester, "a", _button(tester, "Add layer"));
    expect(_names(doc), ["", "a", "a copy", "b", "c"]);
  });

  testWidgets("a layer dropped on the folder button gets a group, and others "
      "are dragged into its folder", (tester) async {
    final doc = await _panel(tester, _doc());
    await _drag(tester, "b", _button(tester, "Put in a new group"));
    expect(_groups(doc), [null, null, "Group 1", null]);
    await _drag(tester, "a", tester.getCenter(find.text("Group 1")));
    expect(_names(doc), ["", "b", "a", "c"]);
    expect(_groups(doc), [null, "Group 1", "Group 1", null]);
    // And out again, to the top.
    await _drag(tester, "a", _half(tester, "c", upper: true));
    expect(_names(doc), ["", "b", "c", "a"]);
    expect(_groups(doc), [null, "Group 1", null, null]);
  });

  testWidgets("a folder is dragged as one, copied and deleted", (tester) async {
    final doc = await _panel(tester, _doc()..groupLayers([1, 2], "G"));
    await _drag(tester, "G", _half(tester, "c", upper: true));
    expect(_names(doc), ["", "c", "a", "b"]);
    expect(_groups(doc), [null, null, "G", "G"]);
    await _drag(tester, "G", _button(tester, "Add layer"));
    expect(_names(doc), ["", "c", "a", "b", "a", "b"]);
    expect(_groups(doc), [null, null, "G", "G", "G copy", "G copy"]);
    expect(doc.layers[2].group!.id, isNot(doc.layers[4].group!.id));
    await _drag(tester, "G copy", _button(tester, "Remove layer"));
    expect(_names(doc), ["", "c", "a", "b"]);
  });

  testWidgets("a mask dropped on the bin is deleted, not its layer", (
    tester,
  ) async {
    final doc = await _panel(
      tester,
      _doc()
        ..addMask()
        ..editingMask = false,
    );
    final drag = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel("Layer mask")),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await drag.moveTo(_button(tester, "Remove layer"));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(doc.layers.last.mask, isNull);
    expect(doc.layers.length, 4);
  });

  testWidgets("Alt-clicking the line under a layer clips it to the one "
      "below", (tester) async {
    final doc = await _panel(tester, _doc());
    final row = tester.getRect(
      find.ancestor(of: find.text("b"), matching: find.byType(ListTile)),
    );
    for (final clipped in [true, false]) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.tapAt(row.bottomCenter - const Offset(0, 2));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(doc.layers[2].clipped, clipped);
    }
  });
}
