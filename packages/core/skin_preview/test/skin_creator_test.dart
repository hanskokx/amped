import "dart:convert";
import "dart:typed_data";

import "package:archive/archive.dart";
import "package:skin_preview/skin_preview.dart";
import "package:test/test.dart";

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile.bytes(key, value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

String? _creator(Map<String, String> files) => skinCreator(
  _zip({
    for (final MapEntry(:key, :value) in files.entries) key: utf8.encode(value),
  }),
);

void main() {
  test("a modern skin's creator is the author in skin.xml", () {
    expect(
      _creator({
        "Skin/skin.xml":
            "<WasabiXML><!-- <author>Old</author> --><skininfo> "
            "<author> Ann &amp; Bo </author></skininfo></WasabiXML>",
        "Skin/readme.txt": "By: Someone else",
      }),
      "Ann & Bo",
    );
  });

  test("a modern skin with no author has none, whatever its readme says", () {
    expect(
      _creator({"skin.xml": "<WasabiXML/>", "readme.txt": "By: Someone"}),
      isNull,
    );
  });

  test("a classic skin's creator is the By line of its readme", () {
    for (final name in ["readme.txt", "Read Me.txt", "README", "x/readme.md"]) {
      expect(
        _creator({"main.bmp": "", name: "Title\r\n\r\n  by:  Cy \r\nmore"}),
        "Cy",
        reason: name,
      );
    }
    expect(_creator({"main.bmp": "", "readme.txt": "Author: Di"}), "Di");
  });

  test("placeholders, other files and other words are no creator", () {
    for (final files in [
      {"readme.txt": "By: [your name]"},
      {"readme.txt": "Nearby: the sea\nBy:\n"},
      {"notes.txt": "By: Someone"},
      {"readme.png": "By: Someone"},
      <String, String>{},
    ]) {
      expect(_creator({"main.bmp": "", ...files}), isNull, reason: "$files");
    }
    expect(skinCreator(Uint8List.fromList([1, 2, 3])), isNull);
  });

  test("an old Latin-1 readme is read", () {
    expect(
      skinCreator(
        _zip({"readme.txt": latin1.encode("By: Ren\u00e9")}),
      ),
      "Ren\u00e9",
    );
  });
}
