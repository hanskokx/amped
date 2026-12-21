import "dart:typed_data";

import "package:amped_cursor/amped_cursor.dart";
import "package:test/test.dart";

import "support.dart";

AnimatedCursor ok(CursorRead<AnimatedCursor> read) => switch (read) {
  CursorReadSucceeded(:final value) => value,
  CursorReadFailed(:final problem) => fail("Failed with $problem"),
};

CursorProblem problemOf(CursorRead<Object?> read) => switch (read) {
  CursorReadFailed(:final problem) => problem,
  CursorReadSucceeded() => fail("Expected a failure"),
};

AnimatedCursor sample({bool ordered = true}) {
  final frames = [
    for (var i = 0; i < 3; i++)
      CursorFrame([
        gradient(16 + i, 16 + i, hotspotX: i, hotspotY: 2),
        gradient(32, 32, hotspotX: 4, hotspotY: i),
      ]),
  ];
  return AnimatedCursor(
    frames: frames,
    steps: ordered
        ? const [CursorStep(0, 3), CursorStep(1, 5), CursorStep(2, 7)]
        : [
            const CursorStep(0, 2),
            const CursorStep(2, 4),
            const CursorStep(1, 6),
            const CursorStep(0, 8),
          ],
    title: "Spinner",
    author: "Test Author",
  );
}

/// A minimal RIFF ACON built by hand from [frames] (`.cur` bytes).
Uint8List handBuiltAni(
  List<Uint8List> frames, {
  int flags = 1,
  List<int>? rates,
  List<int>? seq,
}) {
  void chunk(BytesBuilder to, String id, List<int> data) {
    to.add(id.codeUnits);
    putU32(to, data.length);
    to.add(data);
    if (data.length.isOdd) to.addByte(0);
  }

  final anih = BytesBuilder();
  for (final v in [36, frames.length, seq?.length ?? frames.length, 0, 0]) {
    putU32(anih, v);
  }
  for (final v in [0, 1, 9, flags]) {
    putU32(anih, v);
  }
  final body = BytesBuilder()..add("ACON".codeUnits);
  chunk(body, "anih", anih.toBytes());
  if (rates != null) {
    final b = BytesBuilder();
    for (final v in rates) {
      putU32(b, v);
    }
    chunk(body, "rate", b.toBytes());
  }
  if (seq != null) {
    final b = BytesBuilder();
    for (final v in seq) {
      putU32(b, v);
    }
    chunk(body, "seq ", b.toBytes());
  }
  final fram = BytesBuilder()..add("fram".codeUnits);
  for (final f in frames) {
    chunk(fram, "icon", f);
  }
  chunk(body, "LIST", fram.toBytes());
  final out = BytesBuilder()..add("RIFF".codeUnits);
  putU32(out, body.length);
  out.add(body.toBytes());
  return out.toBytes();
}

void main() {
  group("round trip", () {
    for (final encoding in CurEncoding.values) {
      test("in order, $encoding", () {
        final cursor = sample();
        final read = ok(readAni(writeAni(cursor, encoding: encoding)));
        expect(read, cursor);
        expect(read.title, "Spinner");
        expect(read.author, "Test Author");
        expect(read.totalJiffies, 15);
      });

      test("with a sequence, $encoding", () {
        final cursor = sample(ordered: false);
        expect(ok(readAni(writeAni(cursor, encoding: encoding))), cursor);
      });
    }

    test("no info chunk when there is no title or author", () {
      final cursor = AnimatedCursor.uniform([
        CursorFrame.single(gradient(8, 8)),
      ]);
      final read = ok(readAni(writeAni(cursor)));
      expect(read.title, isNull);
      expect(read, cursor);
    });

    test("the sequence chunk is left out for frames in order", () {
      final ordered = String.fromCharCodes(writeAni(sample()));
      final shuffled = String.fromCharCodes(writeAni(sample(ordered: false)));
      expect(ordered.contains("seq "), isFalse);
      expect(shuffled.contains("seq "), isTrue);
    });
  });

  test("hand-built file with rates and a sequence", () {
    final cur = writeCur(CursorFrame.single(gradient(4, 4)));
    final cursor = ok(
      readAni(
        handBuiltAni([cur, cur], flags: 3, rates: [4, 5, 6], seq: [1, 0, 1]),
      ),
    );
    expect(cursor.frames, hasLength(2));
    expect([for (final s in cursor.steps) s.frame], [1, 0, 1]);
    expect([for (final s in cursor.steps) s.jiffies], [4, 5, 6]);
  });

  test("without a rate chunk the header's rate is used", () {
    final cur = writeCur(CursorFrame.single(gradient(4, 4)));
    final cursor = ok(readAni(handBuiltAni([cur, cur])));
    expect([for (final s in cursor.steps) s.jiffies], [9, 9]);
  });

  group("failures never throw", () {
    test("not an ani", () {
      expect(problemOf(readAni(Uint8List(3))), CursorProblem.notACursor);
      expect(
        problemOf(readAni(writeCur(CursorFrame.single(gradient(4, 4))))),
        CursorProblem.notACursor,
      );
    });

    test("every truncation is a failure", () {
      final file = writeAni(sample());
      for (var n = 0; n < file.length; n++) {
        // The RIFF size no longer matches; chunks cut short fail, and a cut
        // at a chunk border leaves a file without its frames.
        expect(
          readAni(Uint8List.sublistView(file, 0, n)),
          isA<CursorReadFailed<AnimatedCursor>>(),
          reason: "n=$n",
        );
      }
    });

    test("every single-byte corruption returns without throwing", () {
      final file = writeAni(
        AnimatedCursor.uniform([
          CursorFrame.single(gradient(4, 4)),
          CursorFrame.single(gradient(4, 4)),
        ]),
      );
      for (var i = 0; i < file.length; i++) {
        for (final value in [0, 1, 0x7F, 0xFF]) {
          final copy = Uint8List.fromList(file)..[i] = value;
          expect(() => readAni(copy), returnsNormally, reason: "$i=$value");
        }
      }
    });

    test("a sequence naming a missing frame", () {
      final cur = writeCur(CursorFrame.single(gradient(4, 4)));
      expect(
        problemOf(readAni(handBuiltAni([cur], flags: 3, seq: [0, 5]))),
        CursorProblem.malformed,
      );
    });

    test("raw (non-icon) frames are unsupported", () {
      final cur = writeCur(CursorFrame.single(gradient(4, 4)));
      expect(
        problemOf(readAni(handBuiltAni([cur], flags: 0))),
        CursorProblem.unsupported,
      );
    });

    test("a file with no frames", () {
      expect(problemOf(readAni(handBuiltAni([]))), CursorProblem.malformed);
    });

    test("a chunk claiming more than the file holds", () {
      final file = Uint8List.fromList(writeAni(sample()));
      ByteData.sublistView(file).setUint32(16, 0x7FFFFFFF, Endian.little);
      expect(problemOf(readAni(file)), CursorProblem.truncated);
    });

    test("too many frames", () {
      final cur = writeCur(CursorFrame.single(gradient(1, 1)));
      final frames = List.filled(CursorLimits.maxFrames + 1, cur);
      expect(
        problemOf(readAni(handBuiltAni(frames))),
        CursorProblem.tooManyFrames,
      );
    });

    test("a header that claims an absurd step count", () {
      final cur = writeCur(CursorFrame.single(gradient(2, 2)));
      final file = handBuiltAni([cur]);
      // anih data starts at 20; nSteps is at +8.
      ByteData.sublistView(file).setUint32(28, 0xFFFFFFF, Endian.little);
      expect(problemOf(readAni(file)), CursorProblem.tooManyFrames);
    });
  });

  test("model rejects bad values", () {
    final frame = CursorFrame.single(gradient(4, 4));
    expect(
      () => AnimatedCursor(frames: [frame], steps: [const CursorStep(1, 1)]),
      throwsRangeError,
    );
    expect(
      () => AnimatedCursor(frames: [frame], steps: const []),
      throwsRangeError,
    );
  });
}
