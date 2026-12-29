import "dart:typed_data";

import "package:archive/archive.dart";

/// An archive holding a classic skin for each of [names].
Uint8List skinBundle(List<String> names) {
  // A 1x1 24-bit BMP, enough for an archive to count as a skin.
  final bmp = Uint8List(58);
  ByteData.sublistView(bmp)
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(2, bmp.length, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, 1, Endian.little)
    ..setInt32(22, 1, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little);
  final skin = ZipEncoder().encodeBytes(
    Archive()..addFile(ArchiveFile.bytes("Skin/Main.bmp", bmp)),
  );
  final bundle = Archive();
  for (final name in names) {
    bundle.addFile(ArchiveFile.bytes("$name.wsz", skin));
  }
  return ZipEncoder().encodeBytes(bundle);
}
