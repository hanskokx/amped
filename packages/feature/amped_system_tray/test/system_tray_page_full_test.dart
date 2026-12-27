import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_system_tray/amped_system_tray.dart";
import "package:flutter_test/flutter_test.dart";

Future<Uint8List> _png() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    const ui.Rect.fromLTWH(0, 0, 4, 4),
    ui.Paint()..color = const ui.Color(0xFFFF0000),
  );
  final image = await recorder.endRecording().toImage(4, 4);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  group("TrayArtwork", () {
    test("loads, scales and reports a cover once", () async {
      final bytes = await _png();
      var changed = 0;
      final reads = <String>[];
      final artwork = TrayArtwork(
        read: (location) async {
          reads.add(location);
          return bytes;
        },
        changed: () => changed++,
      );
      expect(artwork.of(null), isNull);
      expect(artwork.of("a.mp3"), isNull);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(changed, 1);
      expect(artwork.of("a.mp3"), isNotNull);
      expect(reads, ["a.mp3"]);
    });

    test("a cover that is gone, wrong or too late is dropped", () async {
      var changed = 0;
      final artwork = TrayArtwork(
        read: (location) async => switch (location) {
          "none" => null,
          "bad" => Uint8List.fromList([1, 2, 3]),
          "throws" => throw StateError("no"),
          _ => await _png(),
        },
        changed: () => changed++,
      );
      for (final location in ["none", "bad", "throws"]) {
        artwork.of(location);
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(artwork.of(location), isNull);
      }
      // A newer track replaces the cover still loading.
      artwork
        ..of("slow")
        ..of("none");
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(changed, 0);
    });
  });
}
