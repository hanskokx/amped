import "dart:convert";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";

const _pledit = "[Text]\r\nNormal=#77797D\r\n";

/// "[Text]" and a color, as UTF-16 in [order], behind its byte order mark.
List<int> _utf16(String text, Endian order) {
  final bytes = ByteData((text.length + 1) * 2)..setUint16(0, 0xFEFF, order);
  for (var i = 0; i < text.length; i++) {
    bytes.setUint16((i + 1) * 2, text.codeUnitAt(i), order);
  }
  return bytes.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final encodings = <String, List<int>>{
    "UTF-8": utf8.encode(_pledit),
    "UTF-8 with a mark": utf8.encode("\uFEFF$_pledit"),
    "UTF-16 little-endian": _utf16(_pledit, Endian.little),
    "UTF-16 big-endian": _utf16(_pledit, Endian.big),
    "Latin-1": latin1.encode("; café\r\n$_pledit"),
  };

  for (final MapEntry(key: name, value: bytes) in encodings.entries) {
    test("a skin loads with a playlist file in $name", () async {
      final archive = Archive()
        ..addFile(ArchiveFile.bytes("pledit.txt", bytes));
      final skin = await loadSkinFromArchive(
        ClassicSkinData(name: "base", images: const {}),
        Uint8List.fromList(ZipEncoder().encode(archive)),
      );
      expect(skin.pledit.normal, const ui.Color(0xFF77797D));
    });
  }
}
