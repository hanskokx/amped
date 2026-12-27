import "dart:io";

import "package:amped_cursor/amped_cursor.dart";
import "package:archive/archive.dart";
import "package:test/test.dart";

import "support.dart";

void main() {
  // The cursors that ship in the repo: the bundled classic skin's.
  final skin = File("../amped_classic_skin/assets/skins/Amped-Classic.wsz");

  test("every cursor in the bundled classic skin reads", () {
    final archive = ZipDecoder().decodeBytes(skin.readAsBytesSync());
    final cursors = archive.files.where(
      (f) => f.isFile && f.name.toLowerCase().endsWith(".cur"),
    );
    expect(cursors, isNotEmpty);
    for (final file in cursors) {
      final bytes = file.readBytes()!;
      final read = readCur(bytes);
      expect(
        read,
        isA<CursorReadSucceeded<CursorFrame>>(),
        reason: file.name,
      );
      final frame = (read as CursorReadSucceeded<CursorFrame>).value;
      final image = frame.largest;
      expect(image.width, lessThanOrEqualTo(64), reason: file.name);
      // Some pixel is visible.
      var visible = false;
      for (var i = 3; i < image.rgba.length; i += 4) {
        if (image.rgba[i] != 0) visible = true;
      }
      expect(visible, isTrue, reason: file.name);
      // Writing and reading again keeps the pixels and hotspot.
      for (final encoding in CurEncoding.values) {
        expect(
          (readCur(
                    writeCur(frame, encoding: encoding),
                  )
                  as CursorReadSucceeded<CursorFrame>)
              .value,
          frame,
          reason: "${file.name} $encoding",
        );
      }
    }
  });

  test("truncating a bundled cursor fails cleanly", () {
    final archive = ZipDecoder().decodeBytes(skin.readAsBytesSync());
    final bytes = archive.files
        .firstWhere((f) => f.isFile && f.name.toLowerCase().endsWith(".cur"))
        .readBytes()!;
    for (var n = 0; n < bytes.length; n++) {
      expect(
        readCur(bytes.sublist(0, n)),
        isA<CursorReadFailed<CursorFrame>>(),
        reason: "n=$n",
      );
    }
  });

  test("hand-built bytes still read", () {
    expect(
      readCur(handBuiltOneBitCur()),
      isA<CursorReadSucceeded<CursorFrame>>(),
    );
  });
}
