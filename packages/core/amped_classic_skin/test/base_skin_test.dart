import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_cursor/amped_cursor.dart";
import "package:archive/archive.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("loadBaseSkin decodes every bundled bitmap", () async {
    final skin = await loadBaseSkin();
    expect(skin.name, "Amped Classic");
    for (final name in bundledSkinFiles) {
      final image = skin.image(name);
      expect(image, isNotNull, reason: "$name should be loaded");
      expect(image!.width, greaterThan(0));
    }
  });

  test("loadBaseSkin decodes MAIN.BMP via case-insensitive lookup", () async {
    final skin = await loadBaseSkin();
    final main = skin.image("MAIN.BMP");
    expect(main, isNotNull);
    expect(main!.width, 275);
    expect(main.height, 116);
  });

  test("loadBaseSkin uses only the cursors in the base archive", () async {
    final skin = await loadBaseSkin();

    // The archive ships these cursor files, so those slots use them.
    expect(skin.cursor(SkinCursor.titleBar), isA<CustomMouseCursor>());
    expect(skin.cursor(SkinCursor.close), isA<CustomMouseCursor>());

    // Slots with no file in the archive use the OS cursor, not another
    // skin cursor standing in for them.
    expect(skin.cursor(SkinCursor.normal), SystemMouseCursors.basic);
    expect(skin.cursor(SkinCursor.eqClose), SystemMouseCursors.basic);
  });

  test(
    "a skin without cursor files leaves every slot on the OS cursor",
    () async {
      final skin = await loadSkinFromArchive(
        await loadBaseSkin(),
        _cursorlessSkin(),
        name: "No cursors",
      );

      for (final slot in SkinCursor.values) {
        expect(
          skin.cursor(slot),
          SystemMouseCursors.basic,
          reason: "$slot should be the OS cursor",
        );
      }
    },
  );

  test("a skin's .ani file fills its slot, and wins over the .cur", () async {
    final animated = writeAni(
      AnimatedCursor.uniform([
        CursorFrame.single(CursorImage.blank(8, 8)),
        CursorFrame.single(CursorImage.blank(8, 8)),
      ]),
    );
    final still = writeCur(
      CursorFrame.single(CursorImage.blank(8, 8)),
    );
    final archive = Archive()
      ..addFile(ArchiveFile("normal.ani", animated.length, animated))
      ..addFile(ArchiveFile("posbar.ani", animated.length, animated))
      ..addFile(ArchiveFile("posbar.cur", still.length, still))
      ..addFile(ArchiveFile("close.cur", still.length, still));
    final skin = await loadSkinFromArchive(
      await loadBaseSkin(),
      Uint8List.fromList(ZipEncoder().encode(archive)),
      name: "Animated",
    );

    expect(skin.cursor(SkinCursor.normal), isA<CustomMouseCursor>());
    expect(skin.cursor(SkinCursor.close), isA<CustomMouseCursor>());
    // The slots share one decoded cursor per file; the .ani file of posbar is
    // the one used, so it is not the .cur's cursor.
    expect(skin.cursor(SkinCursor.posbar), isA<CustomMouseCursor>());
    expect(
      skin.cursor(SkinCursor.posbar),
      isNot(same(skin.cursor(SkinCursor.close))),
    );
  });
}

Uint8List _cursorlessSkin() {
  final archive = Archive()
    ..addFile(ArchiveFile("readme.txt", 4, const [104, 105, 33, 10]));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
