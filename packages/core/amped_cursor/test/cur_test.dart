import "dart:typed_data";

import "package:amped_cursor/amped_cursor.dart";
import "package:test/test.dart";

import "support.dart";

CursorFrame ok(CursorRead<CursorFrame> read) => switch (read) {
  CursorReadSucceeded(:final value) => value,
  CursorReadFailed(:final problem) => fail("Failed with $problem"),
};

CursorProblem problemOf(CursorRead<Object?> read) => switch (read) {
  CursorReadFailed(:final problem) => problem,
  CursorReadSucceeded() => fail("Expected a failure"),
};

void main() {
  group("round trip", () {
    for (final encoding in CurEncoding.values) {
      test("one 32x32 image as $encoding", () {
        final frame = CursorFrame.single(
          gradient(32, 32, hotspotX: 5, hotspotY: 9),
        );
        final read = ok(readCur(writeCur(frame, encoding: encoding)));
        expect(read, frame);
        expect(read.images.single.hotspotX, 5);
        expect(read.images.single.hotspotY, 9);
      });

      test("several sizes as $encoding", () {
        final frame = CursorFrame([
          gradient(16, 16, hotspotX: 1, hotspotY: 2),
          gradient(32, 32, hotspotX: 3, hotspotY: 4),
          gradient(48, 40, hotspotX: 47, hotspotY: 39),
        ]);
        expect(ok(readCur(writeCur(frame, encoding: encoding))), frame);
      });

      test("a 256 pixel image as $encoding", () {
        final frame = CursorFrame.single(gradient(256, 256));
        expect(ok(readCur(writeCur(frame, encoding: encoding))), frame);
      });

      test("widths that need row padding as $encoding", () {
        for (final w in [1, 3, 31, 33]) {
          final frame = CursorFrame.single(gradient(w, 5));
          expect(ok(readCur(writeCur(frame, encoding: encoding))), frame);
        }
      });
    }
  });

  test("closestTo and largest pick by size", () {
    final frame = CursorFrame([gradient(16, 16), gradient(32, 32)]);
    expect(frame.largest.width, 32);
    expect(frame.closestTo(20).width, 16);
    expect(frame.closestTo(30).width, 32);
  });

  test("a hand-built 1-bit file reads as expected", () {
    final image = ok(readCur(handBuiltOneBitCur())).images.single;
    expect([image.width, image.height], [2, 2]);
    expect([image.hotspotX, image.hotspotY], [1, 0]);
    // Rows are stored bottom first, so the file's second row is the top one.
    expect(image.rgba.sublist(0, 4), [0, 0, 0, 255]);
    expect(image.rgba.sublist(4, 8), [255, 255, 255, 255]);
    // The bottom row is white, black; the mask hides its right pixel.
    expect(image.rgba.sublist(8, 12), [255, 255, 255, 255]);
    expect(image.rgba.sublist(12, 16), [0, 0, 0, 0]);
  });

  test("a 32-bit image with no alpha uses the AND mask", () {
    final source = gradient(8, 8, seeThrough: false);
    final bytes = writeCur(CursorFrame.single(source));
    // Zero every alpha byte in the XOR bitmap and mask pixel (0,0) in the
    // bottom row, which the file stores first.
    final out = Uint8List.fromList(bytes);
    const dib = 6 + 16;
    for (var i = 0; i < 64; i++) {
      out[dib + 40 + i * 4 + 3] = 0;
    }
    out[dib + 40 + 8 * 8 * 4] = 0x80; // mask, bottom row, x = 0
    final image = ok(readCur(out)).images.single;
    expect(image.rgba[(7 * 8) * 4 + 3], 0);
    expect(image.rgba[(7 * 8 + 1) * 4 + 3], 255);
    expect(image.rgba[3], 255);
  });

  group("failures never throw", () {
    test("not a cursor", () {
      expect(problemOf(readCur(Uint8List(0))), CursorProblem.truncated);
      expect(
        problemOf(readCur(Uint8List.fromList(List.filled(40, 7)))),
        CursorProblem.notACursor,
      );
      // An icon (type 1), not a cursor.
      final icon = Uint8List.fromList(handBuiltOneBitCur())..[2] = 1;
      expect(problemOf(readCur(icon)), CursorProblem.notACursor);
    });

    test("every truncation of valid files is a failure", () {
      final files = [
        handBuiltOneBitCur(),
        writeCur(CursorFrame.single(gradient(8, 8))),
        writeCur(
          CursorFrame.single(gradient(8, 8)),
          encoding: CurEncoding.png,
        ),
      ];
      for (final file in files) {
        for (var n = 0; n < file.length; n++) {
          final read = readCur(Uint8List.sublistView(file, 0, n));
          expect(read, isA<CursorReadFailed<CursorFrame>>(), reason: "n=$n");
        }
      }
    });

    test("every single-byte corruption returns without throwing", () {
      final file = writeCur(CursorFrame.single(gradient(6, 6)));
      for (var i = 0; i < file.length; i++) {
        for (final value in [0, 1, 0x7F, 0xFF]) {
          final copy = Uint8List.fromList(file)..[i] = value;
          expect(() => readCur(copy), returnsNormally, reason: "$i=$value");
        }
      }
    });

    test("zero images, an entry past the end and a zero size", () {
      final none = Uint8List.fromList(handBuiltOneBitCur())..[4] = 0;
      expect(problemOf(readCur(none)), CursorProblem.tooManyFrames);
      final past = Uint8List.fromList(handBuiltOneBitCur())..[18] = 200;
      expect(problemOf(readCur(past)), CursorProblem.truncated);
      final empty = Uint8List.fromList(handBuiltOneBitCur())
        ..[14] = 0
        ..[15] = 0
        ..[16] = 0
        ..[17] = 0;
      expect(problemOf(readCur(empty)), CursorProblem.malformed);
    });

    test("an absurd dimension is refused before allocating", () {
      final file = Uint8List.fromList(handBuiltOneBitCur());
      ByteData.sublistView(file).setInt32(22 + 4, 0x40000000, Endian.little);
      expect(problemOf(readCur(file)), CursorProblem.tooLarge);
    });

    test("too many images in one file", () {
      final b = BytesBuilder();
      putU16(b, 0);
      putU16(b, 2);
      putU16(b, 40);
      b.add(Uint8List(40 * 16));
      expect(problemOf(readCur(b.toBytes())), CursorProblem.tooManyFrames);
    });

    test("an unsupported color depth", () {
      final file = Uint8List.fromList(handBuiltOneBitCur());
      ByteData.sublistView(file).setUint16(22 + 14, 16, Endian.little);
      expect(problemOf(readCur(file)), CursorProblem.unsupported);
    });

    test("a PNG with an absurd header size is refused", () {
      final png = writeCur(
        CursorFrame.single(gradient(4, 4)),
        encoding: CurEncoding.png,
      );
      // Entry payload starts at 22; IHDR width is at +16.
      ByteData.sublistView(png).setUint32(22 + 16, 100000);
      expect(problemOf(readCur(png)), CursorProblem.tooLarge);
    });
  });

  test("model rejects bad values", () {
    expect(() => CursorImage.blank(0, 4), throwsRangeError);
    expect(() => CursorImage.blank(257, 4), throwsRangeError);
    expect(() => CursorImage.blank(4, 4, hotspotX: 4), throwsRangeError);
    expect(
      () => CursorImage(width: 2, height: 2, rgba: Uint8List(3)),
      throwsArgumentError,
    );
    expect(() => CursorFrame([]), throwsRangeError);
  });
}
