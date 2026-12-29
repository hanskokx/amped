import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

const int _black = 0xFF000000;
const int _white = 0xFFFFFFFF;

BitmapDocument _doc() => BitmapDocument.filled(4, 4, _white, isPng: true);

/// Each layer's groups by id, the outermost first.
List<List<int>> _paths(BitmapDocument doc) => [
  for (final layer in doc.layers)
    [for (final group in layer.group?.path ?? const <LayerGroup>[]) group.id],
];

/// The background, and a, b and c above it.
BitmapDocument _four() => _doc()
  ..addLayer("a")
  ..addLayer("b")
  ..addLayer("c");

/// [a, b] in group 1, and that with c in group 2.
BitmapDocument _nested() => _four()
  ..groupLayers([1, 2], "inner")
  ..groupLayers([1, 2, 3], "outer");

void main() {
  test("a group of layers that include a whole group holds it", () {
    expect(_paths(_nested()), [
      <int>[],
      [2, 1],
      [2, 1],
      [2],
    ]);
  });

  test("grouping layers inside a group makes a group there", () {
    final doc = _four()
      ..groupLayers([1, 2, 3], "outer")
      ..groupLayers([1, 2], "inner");
    expect(_paths(doc), [
      <int>[],
      [1, 2],
      [1, 2],
      [1],
    ]);
  });

  test("a lone grouped layer gets a group of its own inside", () {
    final doc = _nested()
      ..active = 3
      ..group("third");
    expect(_paths(doc)[3], [2, 3]);
  });

  test("dissolving a group keeps the groups inside it", () {
    final doc = _nested()..dissolveGroup(2);
    expect(_paths(doc), [
      <int>[],
      [1],
      [1],
      <int>[],
    ]);
  });

  test("leaving a group goes up one level", () {
    final doc = _nested()
      ..active = 1
      ..ungroup();
    expect(_paths(doc), [
      <int>[],
      [2, 1],
      [2],
      [2],
    ]);
  });

  test("a moved layer joins and leaves groups at the depth it lands", () {
    final doc = _nested()..moveLayerTo(0, 1);
    expect(_paths(doc)[1], [2, 1], reason: "between two of the inner group");
    final out = _nested()..moveLayerTo(1, 0);
    expect(_paths(out)[0], <int>[], reason: "away from both of its groups");
    final edge = _nested()..moveLayerTo(1, 3);
    expect(_paths(edge)[3], [2], reason: "still beside the outer one only");
  });

  test("hiding and fading apply at every level", () {
    final doc = _four()
      ..active = 1
      ..fill(0, 0, _black)
      ..groupLayers([1, 2], "inner")
      ..groupLayers([1, 2, 3], "outer");
    expect(doc.pixel(0, 0), _black);
    doc.setGroupOpacity(1, 0.5);
    expect(doc.pixel(0, 0), 0xFF808080);
    doc.setGroupOpacity(2, 0.5);
    expect(doc.pixel(0, 0), 0xFFC0C0C0);
    doc.showGroup(2, visible: false);
    expect(doc.pixel(0, 0), _white);
    expect(doc.layers[1].group!.parent!.visible, isFalse);
  });

  test("nested groups come back from a project file", () {
    final doc = _nested()..setGroupOpacity(2, 0.5);
    final bytes = SkinStudioFile(
      SkinProject.blank(SkinKind.classic, "Sample"),
      layers: {"a.png": doc.saveLayers()},
    ).encode();
    final again = _doc();
    expect(
      again.loadLayers(SkinStudioFile.decode(bytes)!.layers["a.png"]!),
      isTrue,
    );
    expect(_paths(again), _paths(doc));
    expect(again.layers[1].group!.parent!.opacity, 0.5);
  });

  testWidgets("the list indents and folds groups inside groups", (
    tester,
  ) async {
    final doc = _nested();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: SkinStudioLocalizations.localizationsDelegates,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => LayerPanel(
              document: doc,
              onChange: (run) => setState(run),
            ),
          ),
        ),
      ),
    );
    final outer = tester.getTopLeft(find.text("outer")).dx;
    expect(tester.getTopLeft(find.text("inner")).dx, greaterThan(outer));
    // The outer group's heading is above the inner one's.
    expect(
      tester.getTopLeft(find.text("outer")).dy,
      lessThan(tester.getTopLeft(find.text("inner")).dy),
    );
    await tester.tap(find.byTooltip("Collapse group").first);
    await tester.pumpAndSettle();
    expect(find.text("inner"), findsNothing);
    expect(find.text("a"), findsNothing);
    expect(find.text("Background"), findsOneWidget);
  });
}
