import "dart:io";

import "package:amped_tags/amped_tags.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("an MP4 file's bytes are not taken for MP3 frames", () {
    final dir = Directory.systemTemp.createTempSync("channel_count_test");
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File("${dir.path}/book.m4b")
      ..writeAsBytesSync([
        0, 0, 0, 24, ..."ftypM4B ".codeUnits, ...List.filled(12, 0),
        // Sound data that happens to look like an MP3 frame header.
        0xff, 0xfb, 0x90, 0xc0,
      ]);
    expect(readChannelCount(file.path), isNull);
  });
}
