import "dart:convert";
import "dart:io";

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

List<int> _text(String type, String value) =>
    _box(type, _data(1, utf8.encode(value)));

List<int> _freeform(String name, String value) => _box("----", [
  ..._box("name", [..._u32(0), ...latin1.encode(name)]),
  ..._data(1, utf8.encode(value)),
]);

final _ftyp = _box("ftyp", [...latin1.encode("M4A "), ..._u32(0)]);

List<int> _ilst(List<int> items) => _box("meta", [
  ..._u32(0),
  ..._box("hdlr", List.filled(25, 0)),
  ..._box("ilst", items),
]);

/// A Nero chapter list (version 1): start times in 100 ns units.
List<int> _chpl(Map<int, String> chapters) => _box("chpl", [
  1, 0, 0, 0, //
  0, 0, 0, 0,
  chapters.length,
  for (final MapEntry(key: seconds, value: title) in chapters.entries) ...[
    ..._u64(seconds * 10000000),
    title.length,
    ...latin1.encode(title),
  ],
]);

/// An M4A whose chapters are a QuickTime text track: two samples in one
/// chunk, ten and twenty seconds long.
List<int> _chapterTrackFile() {
  final samples = [
    [..._u16(3), ...latin1.encode("One")],
    [..._u16(3), ...latin1.encode("Two")],
  ];
  final mdat = _box("mdat", [...samples[0], ...samples[1]]);
  final track = _box("trak", [
    ..._box("tkhd", [..._u32(0), ..._u32(0), ..._u32(0), ..._u32(2)]),
    ..._box("mdia", [
      ..._box("mdhd", [
        ..._u32(0),
        ..._u32(0),
        ..._u32(0),
        ..._u32(1000),
        ..._u32(30000),
      ]),
      ..._box(
        "minf",
        _box("stbl", [
          ..._box("stts", [
            ..._u32(0), ..._u32(2), //
            ..._u32(1), ..._u32(10000),
            ..._u32(1), ..._u32(20000),
          ]),
          ..._box("stsc", [
            ..._u32(0), ..._u32(1), //
            ..._u32(1), ..._u32(2), ..._u32(1),
          ]),
          ..._box("stsz", [
            ..._u32(0), ..._u32(0), ..._u32(2), //
            ..._u32(5), ..._u32(5),
          ]),
          ..._box("stco", [..._u32(0), ..._u32(1), ..._u32(_ftyp.length + 8)]),
        ]),
      ),
    ]),
  ]);
  final sound = _box("trak", [
    ..._box("tkhd", [..._u32(0), ..._u32(0), ..._u32(0), ..._u32(1)]),
    ..._box("tref", _box("chap", _u32(2))),
  ]);
  return [
    ..._ftyp,
    ...mdat,
    ..._box("moov", [...sound, ...track]),
  ];
}

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync("audiobook_test"));
  tearDown(() => dir.deleteSync(recursive: true));

  String write(List<int> bytes, [String name = "book.m4b"]) =>
      (File("${dir.path}/$name")..writeAsBytesSync(bytes)).path;

  String m4(
    List<int> items, {
    List<int> udta = const [],
    String name = "book.m4b",
  }) => write([
    ..._ftyp,
    ..._box("moov", _box("udta", [...udta, ..._ilst(items)])),
  ], name);

  test("reads an M4B's book from its tags and chapter list", () {
    final path = m4(
      [
        ..._text("©nam", "Baptism of Fire"),
        ..._text("©ART", "Andrzej Sapkowski"),
        ..._text("©alb", "Baptism of Fire"),
        ..._text("©wrt", "Peter Kenny"),
        ..._text("©day", "2014"),
        ..._text("©gen", "Audiobook"),
        ..._text("©pub", "Orion"),
        ..._text("ldes", "The guild is <b>shattered</b> &amp; gone."),
        ..._text("©cmt", "Short"),
        ..._freeform("SERIES", "The Witcher"),
        ..._freeform("SERIES-PART", "3"),
      ],
      udta: _chpl({0: "001", 90: "002"}),
    );

    final book = readAudiobook(path)!;
    expect(book.book, "Baptism of Fire");
    expect(book.title, isNull);
    expect(book.author, "Andrzej Sapkowski");
    expect(book.narrator, "Peter Kenny");
    expect(book.series, "The Witcher #3");
    expect(book.year, "2014");
    expect(book.publisher, "Orion");
    expect(book.description, "The guild is shattered & gone.");
    expect(book.chapters.map((c) => (c.start.inSeconds, c.title)), [
      (0, "001"),
      (90, "002"),
    ]);
  });

  test("the narrator tag beats the composer", () {
    final book = readAudiobook(
      m4([..._text("©wrt", "Composer"), ..._text("©nrt", "Reader")]),
    )!;
    expect(book.narrator, "Reader");
  });

  test("reads a QuickTime chapter track", () {
    final book = readAudiobook(write(_chapterTrackFile()))!;
    expect(book.chapters.map((c) => (c.start.inSeconds, c.title)), [
      (0, "One"),
      (10, "Two"),
    ]);
  });

  test("an M4A is a book by its genre, media type or folder", () {
    final song = m4(_text("©gen", "Rock"), name: "song.m4a");
    expect(readAudiobook(song), isNull);
    expect(readAudiobook(song, inAudiobookFolder: true), isNotNull);
    for (final items in [
      _text("©gen", "Spoken & Audio"),
      _box("stik", _data(21, [2])),
    ]) {
      expect(readAudiobook(m4(items, name: "a.m4a")), isNotNull);
    }
  });

  test("metadata.json beside the file comes first", () {
    File("${dir.path}/metadata.json").writeAsStringSync(
      jsonEncode({
        "title": "The Magicians",
        "authors": ["Lev Grossman"],
        "narrators": ["Mark Bramhall"],
        "series": ["The Magicians #1", "The Magicians Graphic #1-5"],
        "publishedYear": "2009",
        "publisher": "Penguin Audio",
        "genres": ["Fantasy", "Fiction", "Magic", "Queer"],
        "description": "<p>Quentin.</p><p>Brakebills.</p>",
        "chapters": [
          {"start": 0, "title": "Opening Credits"},
          {"start": 34.5, "title": "Brooklyn"},
        ],
      }),
    );
    final path = m4(
      [
        ..._text("©nam", "The Magicians [1]"),
        ..._text("©ART", "Grossman"),
        ..._text("©wrt", "Someone"),
      ],
      name: "part1.m4a",
    );

    final book = readAudiobook(path)!;
    expect(book.book, "The Magicians");
    expect(book.title, "The Magicians [1]");
    expect(book.author, "Lev Grossman");
    expect(book.narrator, "Mark Bramhall");
    expect(book.series, "The Magicians #1");
    expect(book.year, "2009");
    expect(book.publisher, "Penguin Audio");
    expect(book.genre, "Fantasy, Fiction, Magic");
    expect(book.description, "Quentin.\n\nBrakebills.");
    expect(book.chapters.last.start, const Duration(milliseconds: 34500));
  });

  test("a damaged metadata.json or chapter track is passed over", () {
    File("${dir.path}/metadata.json").writeAsStringSync("{not json");
    final path = m4(_text("©nam", "Book"));
    expect(readAudiobook(path)!.book, "Book");

    final whole = _chapterTrackFile();
    final cut = write(whole.sublist(0, whole.length - 30), "cut.m4b");
    expect(readAudiobook(cut)!.chapters, isEmpty);
  });

  test("a metadata.json in a folder of several books names only its own", () {
    File("${dir.path}/metadata.json").writeAsStringSync(
      jsonEncode({
        "title": "Dungeon Crawler Carl",
        "authors": ["Matt Dinniman"],
      }),
    );
    final first = m4(
      _text("©nam", "Dungeon Crawler Carl, Book 1"),
      name: "one.m4b",
    );
    final second = m4(
      _text("©nam", "Carl's Doomsday Scenario: Dungeon Crawler Carl, Book 2"),
      name: "two.m4b",
    );
    expect(readAudiobook(first)!.book, "Dungeon Crawler Carl");
    expect(
      readAudiobook(second)!.book,
      "Carl's Doomsday Scenario: Dungeon Crawler Carl, Book 2",
    );
    expect(readAudiobook(second)!.author, isNull);
  });

  test("an MP3 comment names the reader", () {
    final path = write([0xff, 0xfb, 0x90, 0, 0, 0, 0, 0], "a.mp3");
    writeFileTags(path, {
      TagField.genre: "Audiobook",
      TagField.comment: "Read by Mark Bramhall",
      TagField.track: "0",
      TagField.album: "The Magicians",
    });
    final book = readAudiobook(path)!;
    expect(book.narrator, "Mark Bramhall");
    expect(book.description, isNull);
    expect(book.part, isNull);
  });
}
