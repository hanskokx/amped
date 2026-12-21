import "dart:typed_data";

import "package:amped_cursor/amped_cursor.dart";

/// A cursor image with a distinct color at each pixel, built in code.
CursorImage gradient(
  int width,
  int height, {
  int hotspotX = 0,
  int hotspotY = 0,
  bool seeThrough = true,
}) {
  final rgba = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final o = (y * width + x) * 4;
      rgba[o] = x * 255 ~/ width;
      rgba[o + 1] = y * 255 ~/ height;
      rgba[o + 2] = (x + y) * 7 % 256;
      rgba[o + 3] = seeThrough && (x + y).isEven ? 0 : 255 - (x * 3 % 100);
    }
  }
  return CursorImage(
    width: width,
    height: height,
    rgba: rgba,
    hotspotX: hotspotX,
    hotspotY: hotspotY,
  );
}

void putU16(BytesBuilder b, int v) =>
    b.add((ByteData(2)..setUint16(0, v, Endian.little)).buffer.asUint8List());
void putU32(BytesBuilder b, int v) =>
    b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());

/// A `.cur` with one 2x2, 1-bit DIB image, built byte by byte: palette black
/// and white; the bottom row is white, black and the top row black, white; the
/// bottom-right pixel is masked as transparent.
Uint8List handBuiltOneBitCur() {
  final dib = BytesBuilder();
  putU32(dib, 40);
  putU32(dib, 2); // width
  putU32(dib, 4); // height x 2
  putU16(dib, 1);
  putU16(dib, 1); // bpp
  putU32(dib, 0);
  putU32(dib, 0);
  putU32(dib, 0);
  putU32(dib, 0);
  putU32(dib, 2); // colors used
  putU32(dib, 0);
  dib.add([0, 0, 0, 0, 255, 255, 255, 0]); // palette: black, white
  dib.add([0x80, 0, 0, 0]); // file row 0 (the bottom row): 1,0
  dib.add([0x40, 0, 0, 0]); // file row 1 (the top row): 0,1
  dib.add([0x40, 0, 0, 0]); // mask, bottom row: x=1 transparent
  dib.add([0x00, 0, 0, 0]); // mask, top row
  final payload = dib.toBytes();

  final cur = BytesBuilder();
  putU16(cur, 0);
  putU16(cur, 2);
  putU16(cur, 1);
  cur.add([2, 2, 0, 0]);
  putU16(cur, 1); // hotspot x
  putU16(cur, 0); // hotspot y
  putU32(cur, payload.length);
  putU32(cur, 22);
  cur.add(payload);
  return cur.toBytes();
}
