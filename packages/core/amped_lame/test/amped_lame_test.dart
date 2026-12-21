import "dart:io";
import "dart:math";
import "dart:typed_data";

import "package:amped_lame/amped_lame.dart";
import "package:test/test.dart";

/// A second of a 440 Hz tone, both channels, as the disc gives it.
(Int16List, Int16List) _tone() {
  final samples = Int16List(44100);
  for (var i = 0; i < samples.length; i++) {
    samples[i] = (sin(2 * pi * 440 * i / 44100) * 12000).round();
  }
  return (samples, samples);
}

Uint8List _encode(LameEncoder encoder) {
  final (left, right) = _tone();
  final out = BytesBuilder()
    ..add(encoder.encode(left, right))
    ..add(encoder.flush());
  encoder.close();
  return out.takeBytes();
}

void main() {
  final macOS = Platform.isMacOS;
  final skip = macOS ? null : "LAME is built for macOS only for now";

  test("a constant bitrate makes MP3 frames of about that size", () {
    final mp3 = _encode(LameEncoder.open(bitrate: 128));
    expect(mp3[0], 0xff);
    expect(mp3[1] & 0xe0, 0xe0, reason: "an MP3 frame sync");
    // One second at 128 kbps is about 16 KB.
    expect(mp3.length, inInclusiveRange(14000, 19000));
  }, skip: skip);

  test("a variable bitrate makes MP3 too, and a better quality is bigger", () {
    final best = _encode(LameEncoder.open(vbr: true, quality: 0)).length;
    final small = _encode(LameEncoder.open(vbr: true, quality: 6)).length;
    expect(best, greaterThan(small));
  }, skip: skip);

  test("the length frame is there for the first frame to be replaced", () {
    final encoder = LameEncoder.open(vbr: true, quality: 2);
    final (left, right) = _tone();
    final body = BytesBuilder()
      ..add(encoder.encode(left, right))
      ..add(encoder.flush());
    final tag = encoder.tag();
    encoder.close();
    expect(tag, isNotEmpty);
    expect(tag[0], 0xff, reason: "a frame of its own");
    expect(String.fromCharCodes(tag.sublist(36, 40)), anyOf("Xing", "Info"));
    expect(body.length, greaterThan(tag.length));
  }, skip: skip);
}
