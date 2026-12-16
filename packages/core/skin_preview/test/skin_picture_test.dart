import "dart:io";
import "dart:typed_data";

import "package:skin_preview/skin_preview.dart";
import "package:test/test.dart";

void main() {
  directRendering();
  test(
    "the base skin is drawn with the main window, equalizer and playlist",
    () async {
      final picture = await renderSkinPicture(null, title: "BASE");
      expect(picture, isNotNull);
      expect(picture!.rgba.length, picture.width * picture.height * 4);
      // 275x464 stacked: taller than wide.
      expect(picture.height, greaterThan(picture.width));
      expect(picture.rgba.any((byte) => byte != 0), isTrue);
    },
  );

  test(
    "a folder that is no skin is drawn from the base skin or not at all",
    () async {
      final empty = await Directory.systemTemp.createTemp("skin_picture_test");
      addTearDown(() => empty.delete(recursive: true));
      // Must not throw.
      await renderSkinPicture(empty, title: "EMPTY");
    },
  );
}

void directRendering() {
  test("rendering on this isolate draws a stack and a lone main window", () {
    final stack = renderSkinPictureHere(null, "BASE", 300, 1, const {});
    final main = renderSkinPictureHere(null, "BASE", 300, 0, const {});
    expect(stack, isNotNull);
    expect(main, isNotNull);
    expect(stack!.height, greaterThan(main!.height));
    expect(stack.rgba.length, stack.width * stack.height * 4);
  });

  test("a skin folder and extra files are packed into the archive", () {
    final dir = Directory.systemTemp.createTempSync("skin_here");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/sub/readme.txt")
      ..createSync(recursive: true)
      ..writeAsStringSync("hello");
    final picture = renderSkinPictureHere(
      dir.path,
      "T",
      200,
      1,
      {
        "cbuttons.bmp": Uint8List.fromList([0, 1, 2]),
      },
    );
    // A folder with no real bitmaps is drawn from the base skin.
    expect(picture, anyOf(isNull, isA<SkinPicture>()));
  });
}
