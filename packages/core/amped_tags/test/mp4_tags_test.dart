import "dart:convert";
import "dart:io";

import "package:amped_tags/amped_tags.dart";
import "package:flutter_test/flutter_test.dart";

List<int> _u16(int v) => [v >> 8 & 0xff, v & 0xff];
List<int> _u32(int v) => [..._u16(v >> 16), ..._u16(v)];

List<int> _box(String type, List<int> payload) => [
  ..._u32(8 + payload.length),
  ...latin1.encode(type),
  ...payload,
];

/// An `ilst` item's value: its type (1 UTF-8, 13 JPEG, 21 integer) and bytes.
List<int> _data(int type, List<int> value) =>
    _box("data", [..._u32(type), 0, 0, 0, 0, ...value]);

List<int> _text(String type, String value) =>
    _box(type, _data(1, utf8.encode(value)));

const _jpeg = [0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4];

/// A moov with a stereo 22.05 kHz AAC track, two hours long, and [items].
List<int> _moov(List<int> items) => _box("moov", [
  ..._box("mvhd", [
    0, 0, 0, 0, // Version and flags.
    ..._u32(0), ..._u32(0),
    ..._u32(1000), ..._u32(7200000),
    ...List.filled(80, 0),
  ]),
  ..._box(
    "trak",
    _box(
      "mdia",
      _box(
        "minf",
        _box(
          "stbl",
          _box("stsd", [
            ..._u32(0),
            ..._u32(1),
            ..._box("mp4a", [
              ...List.filled(6, 0),
              ..._u16(1),
              ...List.filled(8, 0),
              ..._u16(2),
              ..._u16(16),
              ..._u32(0),
              ..._u16(22050),
              ..._u16(0),
            ]),
          ]),
        ),
      ),
    ),
  ),
  ..._box(
    "udta",
    _box("meta", [
      ..._u32(0),
      ..._box("hdlr", List.filled(25, 0)),
      ..._box("ilst", items),
    ]),
  ),
]);

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync("mp4_tags_test"));
  tearDown(() => dir.deleteSync(recursive: true));

  /// A file with the metadata after the sound, where many encoders put it.
  String book(List<int> items) =>
      (File("${dir.path}/book.m4b")..writeAsBytesSync([
            ..._box("ftyp", [...latin1.encode("M4B "), ..._u32(0)]),
            ..._box("mdat", List.filled(64, 0)),
            ..._moov(items),
          ]))
          .path;

  test("reads an audiobook's tags, stream details and cover", () {
    final path = book([
      ..._text("©nam", "Book"),
      ..._text("©ART", "Author"),
      ..._text("aART", "Narrator"),
      ..._text("©alb", "Series"),
      ..._text("©day", "2016-05-01T00:00:00Z"),
      ..._text("©wrt", "Writer"),
      ..._text("©cmt", "Unabridged"),
      ..._box("gnre", _data(0, _u16(184))),
      ..._box("trkn", _data(0, [0, 0, ..._u16(3), ..._u16(12), 0, 0])),
      ..._box("disk", _data(0, [0, 0, ..._u16(1), ..._u16(0)])),
      ..._box("tmpo", _data(21, _u16(120))),
      ..._box("----", [
        ..._box("mean", [..._u32(0), ...latin1.encode("com.apple.iTunes")]),
        ..._box("name", [
          ..._u32(0),
          ...latin1.encode("replaygain_track_gain"),
        ]),
        ..._data(1, utf8.encode("-3.20 dB")),
      ]),
      ..._box("covr", _data(13, _jpeg)),
    ]);

    expect(detectFormat(path), TagFormat.mp4);
    final tags = readFileTags(path);
    expect(tags.error, isNull);
    expect(tags.fields, {
      TagField.title: "Book",
      TagField.artist: "Author",
      TagField.albumArtist: "Narrator",
      TagField.album: "Series",
      TagField.year: "2016",
      TagField.composer: "Writer",
      TagField.comment: "Unabridged",
      TagField.genre: "Audiobook",
      TagField.track: "3/12",
      TagField.disc: "1",
      TagField.bpm: "120",
    });
    expect(tags.editable, isEmpty);
    expect(tags.tagTypes, ["MP4"]);
    expect(tags.raw, contains(const TagEntry("©nam", "Book")));
    expect(tags.raw, contains(const TagEntry("covr", "[picture]")));
    expect(tags.stream.duration, const Duration(hours: 2));
    expect(tags.stream.sampleRate, 22050);
    expect(tags.stream.channels, 2);
    expect(tags.stream.replayGain, {"track_gain": "-3.20 dB"});

    final pictures = readFilePictures(path);
    expect(pictures.editable, isTrue);
    expect(pictures.keepsTypes, isFalse);
    expect(pictures.cover?.mimeType, "image/jpeg");
    expect(pictures.cover?.data, _jpeg);
  });

  test("writing is refused and leaves the file as it was", () {
    final path = book(_text("©nam", "Book"));
    final before = File(path).readAsBytesSync();
    expect(
      () => writeFileTags(path, {TagField.title: "New"}),
      throwsA(isA<TagWriteException>()),
    );
    expect(File(path).readAsBytesSync(), before);
  });

  test("a truncated or nonsense file ends without hanging", () {
    final whole = File(book(_text("©nam", "Book"))).readAsBytesSync();
    final cut = File("${dir.path}/cut.m4a")
      ..writeAsBytesSync(whole.sublist(0, whole.length - 10));
    expect(readFileTags(cut.path).fields, isEmpty);
    final zero = File("${dir.path}/zero.m4a")
      ..writeAsBytesSync([
        ..._box("ftyp", latin1.encode("M4A ")),
        ..._u32(3),
        ...latin1.encode("moov"),
      ]);
    expect(readFileTags(zero.path).fields, isEmpty);
    expect(readFilePictures(zero.path).pictures, isEmpty);
  });
}
