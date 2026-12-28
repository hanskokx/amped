import "dart:io";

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
}
