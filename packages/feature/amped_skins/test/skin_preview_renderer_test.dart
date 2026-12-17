import "dart:io";
import "dart:typed_data";

import "package:amped_skins/src/preview/skin_preview_renderer.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("the picture bounds are the pixels that show", () {
    // 4x3 picture, everything clear but two pixels.
    final rgba = Uint8List(4 * 3 * 4);
    void set(int x, int y, int alpha) => rgba[(y * 4 + x) * 4 + 3] = alpha;
    expect(SkinPreviewRenderer.bounds(rgba, 4, 3), isNull);
    set(1, 1, 255);
    set(2, 2, 9);
    set(0, 0, 8); // too faint to count
    expect(SkinPreviewRenderer.bounds(rgba, 4, 3), [1, 1, 2, 2]);
  });

  test("a folder that is not a skin gives no picture", () async {
    final dir = Directory.systemTemp.createTempSync("amped_not_a_skin");
    addTearDown(() => dir.deleteSync(recursive: true));
    expect(await SkinPreviewRenderer.render(dir), isNull);
  });

  test(
    "a modern skin is drawn as a PNG, waiting for the app to be idle",
    () async {
      final dir = Directory.systemTemp.createTempSync("amped_modern_render");
      addTearDown(() => dir.deleteSync(recursive: true));
      final wal = File("../../core/amped_wasabi/assets/skins/Amped-Modern.wal");
      for (final entry in ZipDecoder().decodeBytes(wal.readAsBytesSync())) {
        if (!entry.isFile) continue;
        File("${dir.path}/${entry.name}")
          ..createSync(recursive: true)
          ..writeAsBytesSync(entry.content);
      }

      var idleChecks = 0;
      final png = await SkinPreviewRenderer.render(
        dir,
        name: "Amped Modern",
        whenIdle: () async => idleChecks++,
      );

      expect(png, isNotNull);
      // The PNG signature.
      expect(png!.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(idleChecks, greaterThan(10));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
