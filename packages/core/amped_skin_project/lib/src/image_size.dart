import "dart:typed_data";

/// The width and height of the `.bmp`, `.png`, `.gif` or `.jpg` in [bytes],
/// read from its header; null when they are none of those.
(int, int)? imageSizeOf(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final length = bytes.length;
  if (length >= 26 && bytes[0] == 0x42 && bytes[1] == 0x4D) {
    // The oldest header has 16-bit sizes; a negative height is top-down.
    if (data.getUint32(14, Endian.little) == 12) {
      return (
        data.getUint16(18, Endian.little),
        data.getUint16(20, Endian.little),
      );
    }
    return (
      data.getInt32(18, Endian.little),
      data.getInt32(22, Endian.little).abs(),
    );
  }
  if (length >= 24 && data.getUint32(0) == 0x89504E47) {
    return (data.getUint32(16), data.getUint32(20));
  }
  if (length >= 10 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46) {
    return (data.getUint16(6, Endian.little), data.getUint16(8, Endian.little));
  }
  if (length >= 4 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
    // Walk the segments to the start of the frame, which has the size.
    var at = 2;
    while (at + 9 <= length && bytes[at] == 0xFF) {
      final marker = bytes[at + 1];
      final frame =
          marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC;
      if (frame) return (data.getUint16(at + 7), data.getUint16(at + 5));
      at += 2 + data.getUint16(at + 2);
    }
  }
  return null;
}
