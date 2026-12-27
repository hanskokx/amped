import "dart:io";
import "dart:typed_data";

/// [pixels] (`0xAABBGGRR` words, row by row) as an RGBA PNG.
Uint8List encodePng(Uint32List pixels, int width, int height) {
  final bytes = pixels.buffer.asUint8List(pixels.offsetInBytes, pixels.lengthInBytes);
  final rows = BytesBuilder(copy: false);
  for (var y = 0; y < height; y++) {
    // Each row starts with the filter it was written with: none.
    rows
      ..addByte(0)
      ..add(Uint8List.sublistView(bytes, y * width * 4, (y + 1) * width * 4));
  }
  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8) // bits per channel
    ..setUint8(9, 6); // RGBA
  final png = BytesBuilder()..add(const [137, 80, 78, 71, 13, 10, 26, 10]);
  _chunk(png, "IHDR", header.buffer.asUint8List());
  _chunk(png, "IDAT", zlib.encode(rows.takeBytes()));
  _chunk(png, "IEND", const []);
  return png.takeBytes();
}

void _chunk(BytesBuilder png, String type, List<int> data) {
  final body = Uint8List.fromList([...type.codeUnits, ...data]);
  Uint8List word(int value) => (ByteData(4)..setUint32(0, value)).buffer.asUint8List();
  png
    ..add(word(data.length))
    ..add(body)
    ..add(word(_crc(body)));
}

final List<int> _crcTable = List.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = c.isOdd ? 0xedb88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc(Uint8List bytes) {
  var c = 0xffffffff;
  for (final byte in bytes) {
    c = _crcTable[(c ^ byte) & 0xff] ^ (c >> 8);
  }
  return c ^ 0xffffffff;
}
