import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_tags/amped_tags.dart";
import "package:flutter_test/flutter_test.dart";

List<int> _u16(int v) => [v >> 8 & 0xff, v & 0xff];
List<int> _u32(int v) => [..._u16(v >> 16), ..._u16(v)];
List<int> _u64(int v) => [..._u32(v >> 32), ..._u32(v)];

List<int> _box(String type, List<int> payload) => [
  ..._u32(8 + payload.length),
  ...latin1.encode(type),
  ...payload,
];

List<int> _data(int type, List<int> value) =>
    _box("data", [..._u32(type), 0, 0, 0, 0, ...value]);

const _jpeg = [0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4];
const _png = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 9, 9];

/// The sound: each chunk starts with a word that the offset tables point at.
final List<int> _sound = [
  ...latin1.encode("ONE!"),
  ...List.filled(20, 1),
  ...latin1.encode("TWO!"),
  ...List.filled(20, 2),
];

final _ftyp = _box("ftyp", [...latin1.encode("M4B "), ..._u32(0)]);

/// A moov whose `stco` track and `co64` track point at [first] and [second],
/// with a chapter list and, when given, metadata [items].
List<int> _moov(int first, int second, {List<int>? items}) => _box("moov", [
  ..._box(
    "trak",
    _box(
      "mdia",
      _box(
        "minf",
        _box("stbl", _box("stco", [..._u32(0), ..._u32(1), ..._u32(first)])),
      ),
    ),
  ),
  ..._box(
    "trak",
    _box(
      "mdia",
      _box(
        "minf",
        _box("stbl", _box("co64", [..._u32(0), ..._u32(1), ..._u64(second)])),
      ),
    ),
  ),
  ..._box("udta", [
    ..._box("chpl", latin1.encode("chapters")),
    if (items != null)
      ..._box("meta", [
        ..._u32(0),
        ..._box("hdlr", List.filled(25, 0)),
        ..._box("ilst", items),
      ]),
  ]),
]);

/// `ftyp mdat moov`, or with [moovFirst] `ftyp moov [free] mdat`.
List<int> _file({List<int>? items, bool moovFirst = false, int free = 0}) {
  final padding = free == 0 ? <int>[] : _box("free", List.filled(free - 8, 0));
  final before = moovFirst
      ? _ftyp.length + _moov(0, 0, items: items).length + padding.length
      : _ftyp.length;
  final moov = _moov(before + 8, before + 8 + 24, items: items);
  final mdat = _box("mdat", _sound);
  return [
    ..._ftyp,
    if (moovFirst) ...[...moov, ...padding, ...mdat] else ...[...mdat, ...moov],
  ];
}

int _indexOf(List<int> bytes, String word, [int from = 0]) {
  final wanted = latin1.encode(word);
  for (var i = from; i + wanted.length <= bytes.length; i++) {
    var j = 0;
    while (j < wanted.length && bytes[i + j] == wanted[j]) {
      j++;
    }
    if (j == wanted.length) return i;
  }
  return -1;
}

/// The words the two offset tables of [bytes] point at.
List<String> _pointedAt(List<int> bytes) {
  final data = ByteData.sublistView(Uint8List.fromList(bytes));
  String word(int offset) => latin1.decode(bytes.sublist(offset, offset + 4));
  return [
    word(data.getUint32(_indexOf(bytes, "stco") + 12)),
    word(data.getUint64(_indexOf(bytes, "co64") + 12)),
  ];
}

EmbeddedPicture _picture(
  List<int> bytes, {
  ArtworkType type = ArtworkType.frontCover,
  String mime = "image/jpeg",
}) => EmbeddedPicture(
  type: type,
  mimeType: mime,
  data: Uint8List.fromList(bytes),
);

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync("mp4_writer_test"));
  tearDown(() => dir.deleteSync(recursive: true));

  File write(List<int> bytes, [String name = "book.m4b"]) =>
      File("${dir.path}/$name")..writeAsBytesSync(bytes);

  void save(File file, List<EmbeddedPicture> pictures) =>
      writeFileTags(file.path, {}, pictures: pictures);

  List<List<int>> coversOf(File file) => [
    for (final picture in readFilePictures(file.path).pictures) picture.data,
  ];

  test("M4B and M4A pictures can be edited, those of videos cannot", () {
    for (final name in ["a.m4b", "a.M4A"]) {
      final file = write(_file(), name);
      expect(readFilePictures(file.path).editable, isTrue, reason: name);
    }
    final video = write(_file(), "a.mp4");
    final before = video.readAsBytesSync();
    expect(readFilePictures(video.path).editable, isFalse);
    expect(
      () => save(video, [_picture(_jpeg)]),
      throwsA(isA<TagWriteException>()),
    );
    expect(video.readAsBytesSync(), before);
  });

  test("adds a cover to a file with no metadata, after its sound", () {
    final file = write(_file());
    save(file, [_picture(_jpeg)]);
    expect(coversOf(file), [_jpeg]);
    final bytes = file.readAsBytesSync();
    expect(_pointedAt(bytes), ["ONE!", "TWO!"]);
    expect(_indexOf(bytes, "chapters"), isPositive);
    expect(dir.listSync(), hasLength(1));
  });

  test("moves the offsets when the sound follows the metadata", () {
    final file = write(_file(moovFirst: true));
    save(file, [_picture(_jpeg)]);
    expect(coversOf(file), [_jpeg]);
    expect(_pointedAt(file.readAsBytesSync()), ["ONE!", "TWO!"]);
  });

  test("grows into the free space after the metadata", () {
    final file = write(_file(moovFirst: true, free: 4096));
    final length = file.lengthSync();
    final sound = _indexOf(file.readAsBytesSync(), "ONE!");
    save(file, [_picture(_jpeg)]);
    expect(file.lengthSync(), length);
    expect(_indexOf(file.readAsBytesSync(), "ONE!"), sound);
    expect(_pointedAt(file.readAsBytesSync()), ["ONE!", "TWO!"]);
    expect(coversOf(file), [_jpeg]);
  });

  test("replaces and removes covers, keeping the other items", () {
    final items = [
      ..._box("©nam", _data(1, utf8.encode("Book"))),
      ..._box("covr", _data(13, _jpeg)),
    ];
    final file = write(_file(items: items, moovFirst: true));

    save(file, [_picture(_png, mime: "image/png")]);
    expect(coversOf(file), [_png]);
    expect(readFileTags(file.path).fields[TagField.title], "Book");
    expect(_pointedAt(file.readAsBytesSync()), ["ONE!", "TWO!"]);

    save(file, []);
    expect(coversOf(file), isEmpty);
    expect(_indexOf(file.readAsBytesSync(), "covr"), -1);
    expect(readFileTags(file.path).fields[TagField.title], "Book");
    expect(_pointedAt(file.readAsBytesSync()), ["ONE!", "TWO!"]);
  });

  test("writes the front cover first and no file icon", () {
    final file = write(_file());
    save(file, [
      _picture(_png, type: ArtworkType.fileIcon, mime: "image/png"),
      _picture([..._jpeg, 7], type: ArtworkType.backCover),
      _picture(_jpeg),
    ]);
    expect(coversOf(file), [
      _jpeg,
      [..._jpeg, 7],
    ]);
  });

  test("refuses text changes and images MP4 cannot hold", () {
    final file = write(_file());
    final before = file.readAsBytesSync();
    expect(
      () => writeFileTags(
        file.path,
        {TagField.title: "New"},
        pictures: [_picture(_jpeg)],
      ),
      throwsA(isA<TagWriteException>()),
    );
    expect(
      () => save(file, [
        _picture(latin1.encode("RIFF0000WEBP"), mime: "image/webp"),
      ]),
      throwsA(isA<TagWriteException>()),
    );
    expect(file.readAsBytesSync(), before);
  });

  test("refuses a file it cannot rewrite safely, leaving it as it was", () {
    final whole = _file(moovFirst: true);
    final refused = {
      // The sound is cut off.
      "cut": whole.sublist(0, whole.length - 10),
      // A box inside moov overruns it.
      "damaged": [...whole]..[_indexOf(whole, "stco") - 1] = 200,
      // Fragments hold offsets of their own.
      "fragmented": [...whole, ..._box("moof", [])],
      // An offset that would no longer fit in 32 bits.
      "overflow": [...whole]
        ..setRange(
          _indexOf(whole, "stco") + 12,
          _indexOf(whole, "stco") + 16,
          _u32(0xfffffffe),
        ),
      "no moov": [..._ftyp, ..._box("mdat", _sound)],
    };
    for (final MapEntry(key: name, value: bytes) in refused.entries) {
      final file = write(bytes, "$name.m4b");
      expect(
        () => save(file, [_picture(_jpeg)]),
        throwsA(isA<TagWriteException>()),
        reason: name,
      );
      expect(file.readAsBytesSync(), bytes, reason: name);
    }
  });

  test("leaves the file as it was when the copy cannot be written", () {
    final file = write(_file());
    final before = file.readAsBytesSync();
    Directory("${file.path}.amped-tag").createSync();
    expect(
      () => save(file, [_picture(_jpeg)]),
      throwsA(isA<FileSystemException>()),
    );
    expect(file.readAsBytesSync(), before);
  });
}
