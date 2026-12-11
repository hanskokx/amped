import "dart:io";

import "package:file_drop/file_drop.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory dir;

  String file(String name) =>
      (File("${dir.path}/$name")..createSync(recursive: true)).path;

  setUp(() => dir = Directory.systemTemp.createTempSync("file_drop_test"));
  tearDown(() => dir.deleteSync(recursive: true));

  test("every file passes when no extensions are asked for", () {
    expect(FileDrop.accepts(file("a.mp3"), const [], false), isTrue);
    expect(FileDrop.accepts(file("noextension"), const [], false), isTrue);
  });

  test("only the listed extensions pass, whatever their case", () {
    const extensions = ["mp3", "wsz"];
    expect(FileDrop.accepts(file("a.mp3"), extensions, false), isTrue);
    expect(FileDrop.accepts(file("skin.WSZ"), extensions, false), isTrue);
    expect(FileDrop.accepts(file("a.flac"), extensions, false), isFalse);
  });

  test(
    "the extension is what follows the last dot of the name",
    () {
      const extensions = ["mp3"];
      expect(FileDrop.accepts(file("readme"), extensions, false), isFalse);
      expect(FileDrop.accepts(file(".mp3"), extensions, false), isTrue);
      expect(FileDrop.accepts(file("a.mp3.bak"), extensions, false), isFalse);
    },
  );

  test("a dot in a folder's name is not an extension", () {
    final path = file("my.mp3/track");
    expect(FileDrop.accepts(path, const ["mp3"], false), isFalse);
  });

  test("a folder passes only when folders are asked for", () {
    final folder = Directory("${dir.path}/music")..createSync();
    expect(FileDrop.accepts(folder.path, const ["mp3"], false), isFalse);
    expect(FileDrop.accepts(folder.path, const ["mp3"], true), isTrue);
    expect(FileDrop.accepts(folder.path, const [], true), isTrue);
  });
}
