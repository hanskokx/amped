import "dart:ui" as ui;

import "package:amped_vis/amped_vis.dart";
import "package:amped_visualization/src/classes/vis_title_painter.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const picture = Rect.fromLTWH(10, 20, 400, 200);
  const line = Size(100, 20);
  Rect place(VisTitleStyle style, [Size size = line]) =>
      visTitleRect(picture, size, style, margin: 4);

  test("the title sits where asked, by the part of it asked", () {
    expect(
      place(const VisTitleStyle(x: 0.5, y: 0.5)),
      const Rect.fromLTWH(160, 110, 100, 20),
    );
    expect(place(const VisTitleStyle(align: -1, y: 0.5)).left, 210);
    expect(place(const VisTitleStyle(align: 1, y: 0.5)).right, 210);
  });

  test("the whole title stays inside the picture", () {
    final topLeft = place(const VisTitleStyle(x: 0, y: 0));
    expect(topLeft.topLeft, const Offset(14, 22));
    final bottomRight = place(const VisTitleStyle(x: 1, y: 1, align: -1));
    expect(bottomRight.bottomRight, const Offset(406, 218));
  });

  /// The colored pixels of [title] painted over a picture of [size] on a
  /// screen with [pixels] to each of its own.
  Future<Rect?> inked(
    String title,
    VisTitleStyle style, {
    Size size = const Size(200, 100),
    double pixels = 1,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(pixels);
    paintVisTitle(canvas, Offset.zero & size, title, style, pixels: pixels);
    final width = (size.width * pixels).round();
    final height = (size.height * pixels).round();
    final image = await recorder.endRecording().toImage(width, height);
    final bytes = (await image.toByteData())!;
    image.dispose();
    Rect? found;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        // The red channel: the dark edge has none.
        if (bytes.getUint8((y * width + x) * 4) < 128) continue;
        final dot = Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1);
        found = found?.expandToInclude(dot) ?? dot;
      }
    }
    return found;
  }

  test("it is drawn in its color, at the screen's resolution", () async {
    const style = VisTitleStyle(size: 0.2, color: 0xff0000, y: 0.5);
    final once = (await inked("Song", style))!;
    final twice = (await inked("Song", style, pixels: 2))!;
    expect(once.center.dx, closeTo(100, 3));
    expect(twice.width, closeTo(once.width * 2, 4));
    expect(twice.height, closeTo(once.height * 2, 4));
  });

  test("it is hidden without opacity", () async {
    expect(await inked("Song", const VisTitleStyle(alpha: 0)), isNull);
  });

  test("a long title is cut to the picture's width", () async {
    final ink = (await inked(
      "A very long name " * 20,
      const VisTitleStyle(size: 0.1, y: 0.5),
    ))!;
    expect(ink.left, greaterThanOrEqualTo(2));
    expect(ink.right, lessThanOrEqualTo(198));
    expect(ink.width, greaterThan(150));
  });

  test("the letters to melt are shaped for the picture", () async {
    final mask = await visTitleMask("Song", size: 20, pictureWidth: 300);
    expect(mask.title, "Song");
    expect(mask.alpha, hasLength(mask.width * mask.height));
    // The test font draws each letter as a block.
    expect(mask.alpha, contains(255));
    expect(mask.margin, 5);
    final cut = await visTitleMask(
      "A long name " * 20,
      size: 20,
      pictureWidth: 100,
    );
    expect(cut.width, lessThanOrEqualTo(90));
  });
}
