import "dart:convert";
import "dart:typed_data";

import "package:amped_disc/amped_disc.dart";
import "package:flutter_test/flutter_test.dart";

/// Packs of [type] that carry [texts], one string per track from [first],
/// each ended by a zero, 12 bytes to a pack.
Uint8List _packs(int type, int first, List<String> texts, {int block = 0}) {
  final data = <int>[
    for (final t in texts) ...[...latin1.encode(t), 0],
  ];
  final out = BytesBuilder();
  var number = first;
  var consumed = 0;
  var sequence = 0;
  for (var at = 0; at < data.length; at += 12) {
    final chunk = data.sublist(at, (at + 12).clamp(0, data.length));
    out
      ..addByte(type)
      ..addByte(number)
      ..addByte(sequence++)
      ..addByte(block << 4)
      ..add(chunk)
      ..add(List.filled(12 - chunk.length, 0))
      ..add([0, 0]);
    consumed += chunk.where((b) => b == 0).length;
    number = first + consumed;
  }
  return out.toBytes();
}

void main() {
  test("the album and its tracks are read from packs", () {
    final bytes = BytesBuilder()
      ..add(_packs(0x80, 0, ["Synthetic Test Disc", "Tone 1", "Tone 2"]))
      ..add(_packs(0x81, 0, ["Test Artist", "Tester 1", "Tester 2"]));
    final text = CdText.parse(bytes.toBytes());
    expect(text.album, "Synthetic Test Disc");
    expect(text.artist, "Test Artist");
    expect(text.tracks[1], (title: "Tone 1", artist: "Tester 1"));
    expect(text.tracks[2], (title: "Tone 2", artist: "Tester 2"));
    expect(text.isEmpty, isFalse);
  });

  test("a title longer than a pack runs over into the next", () {
    final long = "A very long track title that fills several packs";
    final text = CdText.parse(_packs(0x80, 0, ["Album", long, "Next"]));
    expect(text.tracks[1]!.title, long);
    expect(text.tracks[2]!.title, "Next");
  });

  test("a tab means the same as the one before", () {
    final text = CdText.parse(_packs(0x81, 0, ["Band", "\t", "Solo"]));
    expect(text.artist, "Band");
    expect(text.tracks[1]!.artist, "Band");
    expect(text.tracks[2]!.artist, "Solo");
  });

  test("a second language block is left alone", () {
    final bytes = BytesBuilder()
      ..add(_packs(0x80, 0, ["Album"]))
      ..add(_packs(0x80, 0, ["Album (second)"], block: 1));
    expect(CdText.parse(bytes.toBytes()).album, "Album");
  });

  test("nothing in it is empty, and noise is ignored", () {
    expect(CdText.parse(Uint8List(0)).isEmpty, isTrue);
    expect(CdText.parse(Uint8List(7)).isEmpty, isTrue);
    expect(CdText.parse(_packs(0x82, 0, ["Writer"])).isEmpty, isTrue);
  });
}
