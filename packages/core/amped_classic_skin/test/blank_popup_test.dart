import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:archive/archive.dart";
import "package:flutter_test/flutter_test.dart";

/// A 24-bit bitmap of [width]×[height] in one color, apart from the [dots].
Uint8List _bmp(
  int width,
  int height,
  int r,
  int g,
  int b, {
  Set<(int, int)> dots = const {},
}) {
  final stride = (width * 3 + 3) & ~3;
  final out = BytesBuilder();
  void le(int value, int bytes) {
    for (var i = 0; i < bytes; i++) {
      out.addByte((value >> (8 * i)) & 0xFF);
    }
  }

  out.add([0x42, 0x4D]);
  le(54 + stride * height, 4);
  le(0, 4);
  le(54, 4);
  le(40, 4);
  le(width, 4);
  le(height, 4);
  le(1, 2);
  le(24, 2);
  le(0, 4);
  le(stride * height, 4);
  le(2835, 4);
  le(2835, 4);
  le(0, 4);
  le(0, 4);
  // Rows are stored bottom up.
  for (var y = height - 1; y >= 0; y--) {
    for (var x = 0; x < width; x++) {
      out.add(dots.contains((x, y)) ? [255, 255, 255] : [b, g, r]);
    }
    out.add(List.filled(stride - width * 3, 0));
  }
  return out.takeBytes();
}

Uint8List _zip(Map<String, List<int>> files) {
  final archive = Archive();
  for (final MapEntry(:key, :value) in files.entries) {
    archive.addFile(ArchiveFile.bytes(key, value));
  }
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

Future<int> _argbAt(ui.Image image, int x, int y) async {
  final data = await image.toByteData();
  final rgba = data!.getUint32((y * image.width + x) * 4);
  return ((rgba & 0xFF) << 24) | (rgba >> 8);
}

const _fill = 0xFF60A0E0;
const _normal = 0xFF3180BC;
const _current = 0xFFA0DAF8;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("popup columns a skin never drew come from the base skin", (
    tester,
  ) async {
    await tester.runAsync(() async {
      final base = await loadBaseSkin();
      final skin = await loadSkinFromArchive(
        base,
        _zip({
          "pledit.bmp": _bmp(280, 186, 0x60, 0xA0, 0xE0),
          "pledit.txt":
              "[Text]\nNormal=#3180BC\nCurrent=#A0DAF8\n"
                      "NormalBG=#000000\n"
                  .codeUnits,
        }),
      );
      final sheet = skin.image("pledit.bmp")!;
      // The faces of the first and last options of ADD, REM, SEL, MISC and
      // LIST: the list's text color, or the current
      // track's when highlighted.
      for (final (x, y, color) in const [
        (2, 151, _normal),
        (25, 113, _current),
        (56, 170, _normal),
        (129, 151, _current),
        (156, 113, _normal),
        (229, 151, _current),
      ]) {
        expect(await _argbAt(sheet, x, y), color, reason: "($x, $y)");
      }
      expect(await _argbAt(sheet, 49, 120), isNot(_fill));
      // The last pixel row of a three and a four option column is painted.
      expect(await _argbAt(sheet, 10, 166), isNot(_fill));
      expect(await _argbAt(sheet, 64, 185), isNot(_fill));
      // The lettering is the list's background.
      var lettering = 0;
      for (var y = 149; y < 167; y++) {
        for (var x = 0; x < 22; x++) {
          // Much darker than the face: every channel under a quarter.
          if (await _argbAt(sheet, x, y) & 0xC0C0C0 == 0) lettering++;
        }
      }
      expect(lettering, greaterThan(20));
      // Everything else stays the skin's.
      expect(await _argbAt(sheet, 10, 80), _fill);
      expect(await _argbAt(sheet, 260, 150), _fill);
    });
  });

  testWidgets("a popup column a skin drew stays its own", (tester) async {
    await tester.runAsync(() async {
      final base = await loadBaseSkin();
      final skin = await loadSkinFromArchive(
        base,
        _zip({
          "pledit.bmp": _bmp(280, 186, 0x60, 0xA0, 0xE0, dots: {(10, 155)}),
        }),
      );
      final sheet = skin.image("pledit.bmp")!;
      expect(await _argbAt(sheet, 10, 155), 0xFFFFFFFF);
      expect(await _argbAt(sheet, 33, 115), _fill);
    });
  });

  test("a comment after a pledit.txt color is ignored", () {
    final colors = parsePlEditConfig(
      "[Text]\nCurrent=#a0daf8 //playing\nSelectedBG=#1c2c38  //around\n",
    );
    expect(colors.current.toARGB32(), 0xFFA0DAF8);
    expect(colors.selectedBg.toARGB32(), 0xFF1C2C38);
  });
}
