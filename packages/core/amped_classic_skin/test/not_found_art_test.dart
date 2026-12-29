import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";

Future<Uint8List> _png(int width, int height) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(const ui.Color(0xFF00FF00), ui.BlendMode.src);
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile.bytes(key, value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // gen_classicart reads a `notfound.bmp` from the skin, which may be a PNG
  // under either name.
  for (final name in ["notfound.bmp", "NotFound.png"]) {
    testWidgets("a skin's $name is its picture for a missing cover", (
      tester,
    ) async {
      final skin = await tester.runAsync(() async {
        final base = await loadBaseSkin();
        return loadSkinFromArchive(base, _zip({name: await _png(7, 5)}));
      });
      expect(skin!.notFoundArt?.width, 7);
      expect(skin.notFoundArt?.height, 5);
    });
  }

  testWidgets("a skin without one has none", (tester) async {
    final skin = await tester.runAsync(loadBaseSkin);
    expect(skin!.notFoundArt, isNull);
  });
}
