import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync("discs"));
  tearDown(() => folder.deleteSync(recursive: true));

  test("disc records round trip, cover bytes intact", () {
    final cover = base64Encode(Uint8List.fromList([0, 1, 255]));
    final records = [
      {"disc_id": "d1", "found": "{}", "cover": cover, "edits": null},
    ];

    writeDiscRecords("${folder.path}/a/discs.sqlite", records);

    expect(readDiscRecords("${folder.path}/a/discs.sqlite"), records);
  });

  test("writing replaces what was there", () {
    final path = "${folder.path}/discs.sqlite";
    writeDiscRecords(path, [
      {"disc_id": "old"},
    ]);

    writeDiscRecords(path, []);

    expect(readDiscRecords(path), isEmpty);
  });

  test("a missing database reads as empty", () {
    expect(readDiscRecords("${folder.path}/none.sqlite"), isEmpty);
    expect(File("${folder.path}/none.sqlite").existsSync(), isFalse);
  });
}
