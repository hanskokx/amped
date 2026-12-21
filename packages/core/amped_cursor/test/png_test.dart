import "dart:typed_data";

import "package:amped_cursor/amped_cursor.dart";
import "package:image/image.dart" as img;
import "package:test/test.dart";

import "support.dart";

void main() {
  test("PNG round trip keeps every pixel", () {
    final source = gradient(20, 12);
    final read = cursorImageFromPng(
      cursorImageToPng(source),
      hotspotX: 3,
      hotspotY: 4,
    );
    final image = (read as CursorReadSucceeded<CursorImage>).value;
    expect(image.rgba, source.rgba);
    expect([image.hotspotX, image.hotspotY], [3, 4]);
  });

  test("a hotspot outside the image is kept inside", () {
    final read = cursorImageFromPng(
      cursorImageToPng(gradient(4, 4)),
      hotspotX: 99,
      hotspotY: 99,
    );
    final image = (read as CursorReadSucceeded<CursorImage>).value;
    expect([image.hotspotX, image.hotspotY], [3, 3]);
  });

  test("an RGB PNG (no alpha) is opaque", () {
    final picture = img.Image(width: 2, height: 1, numChannels: 3)
      ..setPixelRgb(0, 0, 10, 20, 30)
      ..setPixelRgb(1, 0, 40, 50, 60);
    final read = cursorImageFromPng(Uint8List.fromList(img.encodePng(picture)));
    final image = (read as CursorReadSucceeded<CursorImage>).value;
    expect(image.rgba, [10, 20, 30, 255, 40, 50, 60, 255]);
  });

  test("failures", () {
    expect(
      cursorImageFromPng(Uint8List(0)),
      isA<CursorReadFailed<CursorImage>>(),
    );
    final big = Uint8List.fromList(
      img.encodePng(img.Image(width: 300, height: 2)),
    );
    expect(
      (cursorImageFromPng(big) as CursorReadFailed<CursorImage>).problem,
      CursorProblem.tooLarge,
    );
    final png = cursorImageToPng(gradient(8, 8));
    for (var n = 0; n < png.length; n += 7) {
      expect(
        () => cursorImageFromPng(Uint8List.sublistView(png, 0, n)),
        returnsNormally,
      );
    }
  });

  test("PNG frames become an animation and back", () {
    final pngs = [
      for (var i = 1; i <= 3; i++) cursorImageToPng(gradient(8 + i, 8)),
    ];
    final read = animatedCursorFromPngs(pngs, hotspotX: 1, jiffies: 4);
    final cursor = (read as CursorReadSucceeded<AnimatedCursor>).value;
    expect(cursor.frames, hasLength(3));
    expect(cursor.totalJiffies, 12);
    expect(animatedCursorToPngs(cursor), hasLength(3));
    expect(
      animatedCursorFromPngs(const []),
      isA<CursorReadFailed<AnimatedCursor>>(),
    );
  });
}
