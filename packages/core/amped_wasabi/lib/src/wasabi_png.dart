import "package:flutter/foundation.dart";

/// [bytes] without a PNG's `gAMA` chunk; anything else comes back as it is.
///
/// The classic player draws a PNG's colors as stored. Applying the gamma also
/// breaks a picture whose see-through color is named in a `tRNS` chunk: the
/// desktop renderer paints that color over what is behind it.
Uint8List pngWithoutGamma(Uint8List bytes) {
  const signature = [137, 80, 78, 71, 13, 10, 26, 10];
  if (bytes.length < signature.length) return bytes;
  for (var i = 0; i < signature.length; i++) {
    if (bytes[i] != signature[i]) return bytes;
  }
  // The gAMA chunk type, spelled as bytes: as a string it would read as a
  // script member name (`tool/gen_runtime_members.dart` in amped_maki).
  const gamma = [0x67, 0x41, 0x4d, 0x41];
  final view = ByteData.sublistView(bytes);
  // A chunk is its length, its type, that many bytes and a checksum.
  for (var at = signature.length; at + 12 <= bytes.length;) {
    final end = at + 12 + view.getUint32(at);
    if (end > bytes.length) break;
    if (listEquals(bytes.sublist(at + 4, at + 8), gamma)) {
      return Uint8List.fromList([
        ...Uint8List.sublistView(bytes, 0, at),
        ...Uint8List.sublistView(bytes, end),
      ]);
    }
    at = end;
  }
  return bytes;
}
