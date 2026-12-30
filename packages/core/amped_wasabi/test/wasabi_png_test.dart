import "dart:typed_data";

import "package:amped_wasabi/src/wasabi_png.dart";
import "package:flutter_test/flutter_test.dart";

/// A PNG chunk: length, type, [data] and an unchecked CRC.
List<int> chunk(String type, List<int> data) => [
  ...(ByteData(4)..setUint32(0, data.length)).buffer.asUint8List(),
  ...type.codeUnits,
  ...data,
  0,
  0,
  0,
  0,
];

void main() {
  const signature = [137, 80, 78, 71, 13, 10, 26, 10];
  final header = chunk("IHDR", List.filled(13, 1));
  final gamma = chunk("gAMA", [0, 0, 177, 143]);
  final data = chunk("IDAT", "gAMA".codeUnits);

  test("drops a PNG's gamma, which the classic player does not apply", () {
    final png = Uint8List.fromList([
      ...signature,
      ...header,
      ...gamma,
      ...data,
    ]);
    expect(pngWithoutGamma(png), [...signature, ...header, ...data]);
  });

  test("leaves a PNG without one, and anything else, as it is", () {
    for (final bytes in [
      Uint8List.fromList([...signature, ...header, ...data]),
      Uint8List.fromList("BM not a PNG, gAMA".codeUnits),
      Uint8List.fromList([...signature, 0, 0, 0, 99]),
    ]) {
      expect(pngWithoutGamma(bytes), same(bytes));
    }
  });
}
