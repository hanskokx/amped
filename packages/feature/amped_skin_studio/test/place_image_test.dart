import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:image/image.dart" as img;

import "support.dart";

const int _red = 0xFFFF0000;

Uint8List _png(int width, int height) => img.encodePng(
  img.fill(
    img.Image(width: width, height: height, numChannels: 4),
    color: img.ColorRgba8(255, 0, 0, 255),
  ),
);

Future<BitmapDocument> _place(
  WidgetTester tester,
  (String, Uint8List) picked, {
  LogicalKeyboardKey key = LogicalKeyboardKey.enter,
  void Function(BitmapDocument)? beside,
}) async {
  final c = SkinStudioController(sampleProject(), unsaved: true);
  addTearDown(c.dispose);
  final host = FakeHost()..picture = picked;
  await pumpStudio(tester, c, host);
  c
    ..createFile("art.png", size: (16, 16))
    ..open("art.png");
  await tester.pumpAndSettle();
  await tester.tap(find.text("Document"));
  await tester.pumpAndSettle();
  await tester.tap(find.text("Place image..."));
  await tester.pumpAndSettle();
  // The picture is read on another isolate, which only real time reaches.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 500)),
  );
  await tester.pumpAndSettle();
  if (beside != null) {
    beside(c.bitmapFor("art.png")!);
    c.bitmapFor("art.png")!.picks.changed();
    await tester.pumpAndSettle();
  }
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
  return c.bitmapFor("art.png")!;
}

void main() {
  testWidgets("a picture is placed as a layer in the middle, named after its "
      "file", (tester) async {
    final doc = await _place(tester, ("logo.png", _png(4, 4)));
    expect([for (final layer in doc.layers) layer.name], ["", "logo"]);
    final pixels = doc.layers[1].pixels;
    expect((pixels[6 * 16 + 6], pixels[9 * 16 + 9]), (_red, _red));
    expect((pixels[5 * 16 + 5], pixels[10 * 16 + 10]), (0, 0));
    expect(doc.picks.selection, isNull);
  });

  testWidgets("a picture too large is made to fit", (tester) async {
    final doc = await _place(tester, ("wide.png", _png(64, 32)));
    final pixels = doc.layers[1].pixels;
    expect((pixels[4 * 16], pixels[11 * 16 + 15]), (_red, _red));
    expect((pixels[3 * 16], pixels[12 * 16]), (0, 0));
  });

  testWidgets("a file that is no picture places nothing", (tester) async {
    final doc = await _place(tester, ("notes.png", Uint8List.fromList([1, 2])));
    expect(doc.layers, hasLength(1));
    expect(
      find.textContaining("Could not place notes.png"),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip("Dismiss message"));
    await tester.pumpAndSettle();
    expect(find.textContaining("Could not place"), findsNothing);
  });

  testWidgets("escape takes a picture being placed back", (tester) async {
    final doc = await _place(
      tester,
      ("logo.png", _png(4, 4)),
      key: LogicalKeyboardKey.escape,
    );
    expect(doc.layers, hasLength(1));
    expect((doc.canUndo, doc.canRedo), (false, false));
    expect(doc.picks.selection, isNull);
  });

  testWidgets("escape takes only the placed layer back after another edit", (
    tester,
  ) async {
    final doc = await _place(
      tester,
      ("logo.png", _png(4, 4)),
      key: LogicalKeyboardKey.escape,
      beside: (doc) => doc.lockLayer(0, locked: true),
    );
    expect(doc.layers, hasLength(1));
    expect(doc.layers.single.locked, isTrue);
  });
}
