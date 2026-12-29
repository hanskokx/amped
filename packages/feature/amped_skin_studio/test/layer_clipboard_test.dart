import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

const int _red = 0xFFFF0000;

Future<(SkinStudioController, BitmapDocument)> _open(
  WidgetTester tester,
) async {
  final c = SkinStudioController(sampleProject(), unsaved: true);
  addTearDown(c.dispose);
  await pumpStudio(tester, c, FakeHost());
  c
    ..createFile("art.png", size: (16, 16))
    ..open("art.png");
  await tester.pumpAndSettle();
  final doc = c.bitmapFor("art.png")!
    ..addLayer("a")
    ..beginStep()
    ..setPixel(3, 3, _red);
  c.commit("art.png");
  await tester.pumpAndSettle();
  return (c, doc);
}

Future<void> _chord(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

List<String> _names(BitmapDocument doc) => [
  for (final layer in doc.layers) layer.name,
];

void main() {
  testWidgets("with nothing selected, the layer is copied and pasted whole", (
    tester,
  ) async {
    final (_, doc) = await _open(tester);
    doc
      ..setOpacity(0.5)
      ..addMask();
    await _chord(tester, LogicalKeyboardKey.keyC);
    await _chord(tester, LogicalKeyboardKey.keyV);
    expect(_names(doc), ["", "a", "a"]);
    expect(doc.layers[2].opacity, 0.5);
    expect(doc.layers[2].mask, isNotNull);
    expect(doc.layers[2].pixels, isNot(same(doc.layers[1].pixels)));
    expect(doc.active, 2);
  });

  testWidgets("a selection is pasted as a layer of its own", (tester) async {
    final (_, doc) = await _open(tester);
    await _chord(tester, LogicalKeyboardKey.keyA);
    await _chord(tester, LogicalKeyboardKey.keyC);
    await _chord(tester, LogicalKeyboardKey.keyV);
    expect(doc.layers, hasLength(3));
    expect(doc.layers[2].pixels[3 * 16 + 3], _red);
    doc.undo();
    expect(doc.layers, hasLength(2), reason: "one step");
  });

  testWidgets("layers are cut, and pasted into another picture", (
    tester,
  ) async {
    final (c, doc) = await _open(tester);
    await _chord(tester, LogicalKeyboardKey.keyX);
    expect(_names(doc), [""]);
    c
      ..createFile("other.png", size: (8, 24))
      ..open("other.png");
    await tester.pumpAndSettle();
    await _chord(tester, LogicalKeyboardKey.keyV);
    final other = c.bitmapFor("other.png")!;
    expect(_names(other), ["", "a"]);
    expect(other.layers[1].pixels, hasLength(8 * 24));
    expect(other.layers[1].pixels[3 * 8 + 3], _red);
  });

  testWidgets("a group is copied with what is in it", (tester) async {
    final (_, doc) = await _open(tester);
    doc
      ..addLayer("b")
      ..groupLayers([1, 2], "G");
    doc.picks.group = doc.layers[1].group!.id;
    await _chord(tester, LogicalKeyboardKey.keyC);
    doc.picks.group = null;
    doc.active = 0;
    await _chord(tester, LogicalKeyboardKey.keyV);
    expect(_names(doc), ["", "a", "b", "a", "b"]);
    expect(doc.layers[1].group!.name, "G");
    expect(doc.layers[1].group!.id, isNot(doc.layers[3].group!.id));
    expect(doc.layers[3].group!.id, doc.layers[4].group!.id);
  });
}
