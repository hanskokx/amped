import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_skins/amped_skins.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile(key, value.length, value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final bmp = utf8.encode("BM");

  testWidgets("the bundled classic skin, which has PNG bitmaps, is shown", (
    tester,
  ) async {
    await tester.runAsync(() async {
      final bytes = await File(
        "../../core/amped_classic_skin/assets/skins/Amped-Classic.wsz",
      ).readAsBytes();
      expect(
        await SkinManager.needsDesktop(bytes, fileName: "Amped-Classic.wsz"),
        isFalse,
      );
    });
  });

  test("a modern skin needs the desktop app", () async {
    final bytes = await File(
      "../../core/amped_wasabi/assets/skins/Amped-Modern.wal",
    ).readAsBytes();
    expect(
      await SkinManager.needsDesktop(bytes, fileName: "Amped-Modern.wal"),
      isTrue,
    );
  });

  test("a skin with an Audacious layout needs the desktop app", () async {
    final bytes = _zip({
      "main.bmp": bmp,
      "skin.hints": utf8.encode("[skin]\nmainwinWidth=300\n"),
    });
    for (final name in ["layout.zip", "layout.wsz"]) {
      expect(
        await SkinManager.needsDesktop(bytes, fileName: name),
        isTrue,
        reason: name,
      );
    }
  });

  test("a tarball is an Audacious skin", () async {
    final tar = Uint8List.fromList(
      TarEncoder().encode(
        Archive()..addFile(ArchiveFile("main.bmp", bmp.length, bmp)),
      ),
    );
    expect(
      await SkinManager.needsDesktop(tar, fileName: "skin.tar"),
      isTrue,
    );
  });

  test("a classic zip is shown", () async {
    expect(
      await SkinManager.needsDesktop(
        _zip({"main.bmp": bmp}),
        fileName: "classic.zip",
      ),
      isFalse,
    );
  });

  test("a file that is no skin archive is refused", () async {
    await expectLater(
      SkinManager.needsDesktop(
        Uint8List.fromList(utf8.encode("not a skin")),
        fileName: "notes.txt",
      ),
      throwsFormatException,
    );
  });
}
