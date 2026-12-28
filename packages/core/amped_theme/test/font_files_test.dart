import "dart:io";
import "dart:typed_data";

import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";

List<FontFace> _faces(String path) {
  final bytes = File(path).readAsBytesSync();
  return readFontFaces(
    (offset, length) => bytes.sublist(offset, offset + length),
  );
}

void main() {
  test("a font file says its family and what kind it is", () {
    final inter = _faces("fonts/Inter-Bold.ttf").single;
    expect(inter.family, "Inter");
    expect(inter.kind, FontKind.sansSerif);
    final mono = _faces("fonts/JetBrainsMonoNL-Regular.ttf").single;
    expect(mono.family, "JetBrains Mono NL");
    expect(mono.kind, FontKind.monospaced);
  });

  test("a file that is no font has no faces", () {
    expect(_faces("pubspec.yaml"), isEmpty);
  });

  test("a collection has the faces at its offsets", () {
    final font = File("fonts/Inter-Bold.ttf").readAsBytesSync();
    const start = 16;
    final bytes = Uint8List(start + font.length)..setAll(start, font);
    final data = ByteData.sublistView(bytes)
      ..setUint32(0, 0x74746366) // "ttcf"
      ..setUint32(4, 0x00010000)
      ..setUint32(8, 1)
      ..setUint32(12, start);
    // A table's offset counts from the start of the file.
    for (var i = 0; i < data.getUint16(start + 4); i++) {
      final at = start + 12 + i * 16 + 8;
      data.setUint32(at, data.getUint32(at) + start);
    }
    List<FontFace> faces() => readFontFaces(
      (offset, length) => bytes.sublist(offset, offset + length),
    );
    expect(faces().single.family, "Inter");

    data.setUint32(8, 100000);
    expect(faces(), isEmpty);
  });
}
