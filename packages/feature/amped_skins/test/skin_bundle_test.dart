import "dart:convert";
import "dart:typed_data";

import "package:amped_skins/amped_skins.dart";
import "package:amped_skins/src/classes/skin_bundle.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile.bytes(key, value));
  }
  return ZipEncoder().encodeBytes(archive);
}

Uint8List _tarGz(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile.bytes(key, value));
  }
  return const GZipEncoder().encodeBytes(TarEncoder().encodeBytes(archive));
}

/// A 1x1 24-bit BMP, enough for an archive to count as a skin.
List<int> _bmp() {
  final out = Uint8List(58);
  ByteData.sublistView(out)
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(2, out.length, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, 1, Endian.little)
    ..setInt32(22, 1, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little);
  return out;
}

void main() {
  final classic = _zip({"Folder/Main.bmp": _bmp()});
  final tarball = _tarGz({"Folder/Main.bmp": _bmp()});
  final modern = _zip({"skin.xml": utf8.encode("<WinampAbstractionLayer/>")});
  final notASkin = _tarGz({"Meter/skin.cfg": utf8.encode("a=1")});

  List<String> names(Uint8List bytes, {int? maxSkins, int? maxBytes}) => [
    for (final skin in skinsInBundle(
      bytes,
      formats: SkinManager.defaultFormats,
      maxSkins: maxSkins ?? bundleSkinLimit,
      maxBytes: maxBytes ?? bundleByteLimit,
    ))
      skin.fileName,
  ];

  test("lists the skins in a bundle by path, skipping everything else", () {
    expect(
      names(
        _zip({
          "b.wsz": classic,
          "a/c.wal": modern,
          "readme.txt": utf8.encode("hello"),
          "meters.tar.gz": notASkin,
          "broken.wsz": [1, 2, 3],
          "__MACOSX/b.wsz": classic,
          "._b.wsz": classic,
        }),
      ),
      ["c.wal", "b.wsz"],
    );
  });

  test("opens a bundle inside a bundle, but no deeper", () {
    final inner = _tarGz({"red.tar.gz": tarball});
    expect(names(_tarGz({"colors.tar.gz": inner})), ["red.tar.gz"]);
    expect(
      names(
        _tarGz({
          "outer.tar.gz": _tarGz({"colors.tar.gz": inner}),
        }),
      ),
      isEmpty,
    );
  });

  test("numbers skins that would replace one another", () {
    expect(
      names(_zip({"a/Red.wsz": classic, "b/red.wsz": classic})),
      ["Red.wsz", "red (2).wsz"],
    );
  });

  test("stops at the skin and byte limits", () {
    final bundle = _zip({"a.wsz": classic, "b.wsz": classic});
    expect(names(bundle, maxSkins: 1), ["a.wsz"]);
    expect(names(bundle, maxBytes: classic.length), ["a.wsz"]);
  });

  test("finds nothing in a file that is no archive or has no skins", () {
    expect(names(Uint8List.fromList([1, 2, 3])), isEmpty);
    expect(names(notASkin), isEmpty);
  });
}
