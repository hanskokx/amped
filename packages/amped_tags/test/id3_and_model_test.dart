import "dart:convert";
import "dart:typed_data";

import "package:amped_tags/amped_tags.dart";
import "package:flutter_test/flutter_test.dart";

Uint8List _frame22(String id, List<int> data) => Uint8List.fromList([
  ...latin1.encode(id),
  (data.length >> 16) & 0xff,
  (data.length >> 8) & 0xff,
  data.length & 0xff,
  ...data,
]);

Uint8List _tag(int major, List<int> body, {int flags = 0}) {
  final size = body.length;
  return Uint8List.fromList([
    0x49, 0x44, 0x33, major, 0, flags, //
    (size >> 21) & 0x7f, (size >> 14) & 0x7f, (size >> 7) & 0x7f, size & 0x7f,
    ...body,
  ]);
}

List<int> _frame(String id, List<int> data, {int flags = 0, bool v4 = false}) {
  final size = data.length;
  return [
    ...latin1.encode(id),
    if (v4) ...[
      (size >> 21) & 0x7f,
      (size >> 14) & 0x7f,
      (size >> 7) & 0x7f,
      size & 0x7f,
    ] else ...[
      (size >> 24) & 0xff,
      (size >> 16) & 0xff,
      (size >> 8) & 0xff,
      size & 0xff,
    ],
    flags >> 8,
    flags & 0xff,
    ...data,
  ];
}

List<int> _text(String value, {int encoding = 0}) => [
  encoding,
  ...latin1.encode(value),
];

void main() {
  group("ID3v2 editing", () {
    test(
      "every field is written, read back, and removed by an empty value",
      () {
        for (final version in [3, 4]) {
          final tag = version == 3
              ? Id3v2Tag.empty()
              : Id3v2Tag.parse(_tag(4, const []));
          expect(tag.version, version);
          final values = {
            TagField.title: "Title",
            TagField.artist: "Artist",
            TagField.album: "Album",
            TagField.albumArtist: "Album Artist",
            TagField.year: "1999",
            TagField.genre: "Rock",
            TagField.comment: "A comment",
            TagField.composer: "Composer",
            TagField.publisher: "Publisher",
            TagField.disc: "1/2",
            TagField.track: "3/12",
            TagField.bpm: "120",
            TagField.acoustIdFingerprint: "FINGERPRINT",
          };
          values.forEach(tag.set);
          final back = Id3v2Tag.parse(tag.toBytes());
          expect(back.fields, values, reason: "v2.$version");
          expect(back.entries, hasLength(greaterThanOrEqualTo(values.length)));
          // Replacing keeps one frame; an empty value removes it.
          tag
            ..set(TagField.title, "Other")
            ..set(TagField.comment, "Second")
            ..set(TagField.acoustIdFingerprint, "NEW");
          expect(tag.fields[TagField.title], "Other");
          expect(tag.fields[TagField.comment], "Second");
          expect(tag.fields[TagField.acoustIdFingerprint], "NEW");
          for (final field in values.keys) {
            tag.set(field, "");
          }
          expect(tag.fields, isEmpty);
        }
      },
    );

    test("text beyond Latin-1 is written as UTF-16 in v2.3", () {
      final tag = Id3v2Tag.empty()
        ..set(TagField.title, "日本語")
        ..set(TagField.comment, "日本語");
      final back = Id3v2Tag.parse(tag.toBytes());
      expect(back.fields[TagField.title], "日本語");
      expect(back.fields[TagField.comment], "日本語");
    });

    test("padding fills a tag to the size asked for, else adds some", () {
      final tag = Id3v2Tag.empty()..set(TagField.title, "T");
      expect(tag.toBytes(fitTo: 500), hasLength(500));
      expect(tag.toBytes(padding: 10).length, lessThan(100));
      expect(tag.toBytes(fitTo: 12).length, greaterThan(12));
    });

    test("pictures are replaced where the first one was", () {
      final tag = Id3v2Tag.empty()
        ..set(TagField.title, "T")
        ..setPictures([
          EmbeddedPicture(
            type: ArtworkType.fromCode(3),
            mimeType: "image/png",
            description: "front",
            data: Uint8List.fromList([1, 2, 3]),
          ),
          EmbeddedPicture(
            type: ArtworkType.fromCode(4),
            mimeType: "",
            description: "",
            data: Uint8List.fromList([4]),
          ),
          EmbeddedPicture(
            type: ArtworkType.fromCode(0),
            mimeType: "image/jpeg",
            description: "日本",
            data: Uint8List.fromList([5]),
          ),
        ]);
      final back = Id3v2Tag.parse(tag.toBytes());
      expect(back.pictures, hasLength(3));
      expect(back.pictures.first.description, "front");
      expect(back.pictures.first.data, [1, 2, 3]);
      expect(back.pictures[2].description, "日本");
      expect(back.entries.any((e) => e.name == "APIC"), isTrue);
      tag.setPictures(const []);
      expect(tag.pictures, isEmpty);
    });
  });

  group("ID3v2 reading", () {
    test("an ID3v2.2 tag is read as v2.3", () {
      final bytes = _tag(2, [
        ..._frame22("TT2", _text("Old Title")),
        ..._frame22("TP1", _text("Old Artist")),
        ..._frame22("PIC", [0, ...latin1.encode("PNG"), 3, 0, 9, 9]),
        ..._frame22("XXX", [1]),
      ]);
      final tag = Id3v2Tag.parse(bytes);
      expect(tag.version, 3);
      expect(tag.fields[TagField.title], "Old Title");
      expect(tag.fields[TagField.artist], "Old Artist");
      expect(tag.pictures.single.mimeType, "image/png");
      expect(tag.pictures.single.data, [9, 9]);
    });

    test("text encodings, genres and comments are decoded", () {
      final bytes = _tag(3, [
        ..._frame("TIT2", [1, 0xff, 0xfe, 0x41, 0, 0x42, 0]),
        ..._frame("TPE1", [2, 0xfe, 0xff, 0, 0x43]),
        ..._frame("TALB", [3, ...utf8.encode("Ünï")]),
        ..._frame("TCON", _text("(17)")),
        ..._frame("COMM", [
          0,
          ...latin1.encode("eng"),
          ...latin1.encode("iTunNORM"),
          0,
          ...latin1.encode("skip"),
        ]),
        ..._frame("COMM", [
          0,
          ...latin1.encode("eng"),
          ...latin1.encode("note"),
          0,
          ...latin1.encode("kept"),
        ]),
        ..._frame("TXXX", [
          0,
          ...latin1.encode("ALBUMARTIST"),
          0,
          ...latin1.encode("AA"),
        ]),
        ..._frame("WXXX", [
          0,
          ...latin1.encode("site"),
          0,
          ...latin1.encode("http://x"),
        ]),
        ..._frame("WOAR", latin1.encode("http://y")),
        ..._frame("USLT", [
          0,
          ...latin1.encode("eng"),
          0,
          ...latin1.encode("la la"),
        ]),
        ..._frame("PRIV", [1, 2, 3]),
        ..._frame("TBPM", const []),
      ]);
      final tag = Id3v2Tag.parse(bytes);
      expect(tag.fields[TagField.title], "AB");
      expect(tag.fields[TagField.artist], "C");
      expect(tag.fields[TagField.album], "Ünï");
      expect(tag.fields[TagField.genre], "Rock");
      expect(tag.fields[TagField.comment], "kept");
      expect(tag.fields[TagField.albumArtist], "AA");
      final entries = {for (final e in tag.entries) e.name: e.value};
      expect(entries["WXXX"], "site: http://x");
      expect(entries["WOAR"], "http://y");
      expect(entries["USLT"], "la la");
      expect(entries["PRIV"], "[3 bytes]");
      expect(entries["TBPM"], "");
      expect(tag.userText("albumartist"), "AA");
      expect(tag.userText("nothing"), isNull);
      expect(tag.text("TBPM"), isNull);
    });

    test("genre spellings", () {
      String genre(String raw) => Id3v2Tag.parse(
        _tag(3, _frame("TCON", _text(raw))),
      ).fields[TagField.genre]!;
      expect(genre("(17)Heavy"), "Heavy");
      expect(genre("17"), "Rock");
      expect(genre("(999)"), "(999)");
      expect(genre("Plain"), "Plain");
    });

    test("v2.4 frames carry sync-safe sizes, flags and plain-size writers", () {
      final good = _tag(4, [
        ..._frame("TIT2", [3, ...utf8.encode("Four")], v4: true),
        ..._frame(
          "TPE1",
          [0, 0, 0, 0, 4, 0x41],
          flags: 0x0041 | 0x0001,
          v4: true,
        ),
        ..._frame("TALB", [0, 0x41, 0xff, 0, 0x42], flags: 0x0002, v4: true),
        ..._frame("TPE2", [0, 0x41], flags: 0x0008, v4: true),
        ..._frame("TCON", _text("Rock"), flags: 0x0040 | 0x0001, v4: true),
      ]);
      final tag = Id3v2Tag.parse(good);
      expect(tag.version, 4);
      expect(tag.fields[TagField.title], "Four");
      // A compressed frame is listed but not read.
      expect(
        tag.entries.firstWhere((e) => e.name == "TPE2").value,
        contains("compressed"),
      );
      expect(tag.fields[TagField.albumArtist], isNull);

      // An old iTunes wrote plain (not sync-safe) sizes: 0x81 is no sync-safe.
      final long = List.filled(200, 0x61);
      final plain = _tag(4, [
        ...latin1.encode("TIT2"),
        0,
        0,
        0,
        201,
        0,
        0,
        0,
        ...long,
        ...latin1.encode("TPE1"),
        0,
        0,
        0,
        2,
        0,
        0,
        0,
        0x41,
      ]);
      expect(
        Id3v2Tag.parse(plain).fields[TagField.title],
        "a" * 200,
      );
    });

    test("whole-tag unsynchronisation and an extended header are undone", () {
      final frame = _frame("TIT2", [0, 0x41, 0xff, 0x42]);
      // Unsynchronised: a zero follows each 0xff.
      final body = [
        ...frame.sublist(0, frame.length - 1),
        0,
        frame.last,
      ];
      final tag = Id3v2Tag.parse(_tag(3, body, flags: 0x80));
      expect(tag.fields[TagField.title], "AÿB");
      final extended = Id3v2Tag.parse(
        _tag(3, [
          0,
          0,
          0,
          2,
          0,
          0,
          ..._frame("TIT2", _text("Ext")),
        ], flags: 0x40),
      );
      expect(extended.fields[TagField.title], "Ext");
      final extended4 = Id3v2Tag.parse(
        _tag(4, [
          0,
          0,
          0,
          6,
          1,
          0,
          ..._frame("TIT2", [3, 0x45], v4: true),
        ], flags: 0x40),
      );
      expect(extended4.fields[TagField.title], "E");
    });

    test("the header is checked and the size read", () {
      final bytes = _tag(3, _frame("TIT2", _text("x")));
      expect(Id3v2Tag.isAt(bytes, 0), isTrue);
      expect(Id3v2Tag.isAt(bytes, 1), isFalse);
      expect(Id3v2Tag.sizeFromHeader(bytes), bytes.length);
      final footer = _tag(4, const [], flags: 0x10);
      expect(Id3v2Tag.sizeFromHeader(footer), 20);
      expect(() => Id3v2Tag.parse(Uint8List(12)), throwsFormatException);
      expect(
        () => Id3v2Tag.parse(bytes.sublist(0, bytes.length - 3)),
        throwsFormatException,
      );
    });

    test("a picture frame that is too short is skipped", () {
      final tag = Id3v2Tag.parse(
        _tag(3, [
          ..._frame("APIC", [0, 1]),
          ..._frame("APIC", [0, ...latin1.encode("jpeg"), 0]),
        ]),
      );
      expect(tag.pictures, isEmpty);
    });
  });

  group("ID3v1", () {
    test("fields are set, trimmed to their size, and read back", () {
      final tag = Id3v1Tag.empty();
      for (final field in Id3v1Tag.supported) {
        tag.set(field, "x");
      }
      tag
        ..set(TagField.title, "T" * 40)
        ..set(TagField.artist, "Ünï ☃")
        ..set(TagField.album, "Album")
        ..set(TagField.year, "19999")
        ..set(TagField.track, "7/12")
        ..set(TagField.comment, "c" * 40)
        ..set(TagField.genre, "rock");
      for (final field in TagField.values.where(
        (f) => !Id3v1Tag.supported.contains(f),
      )) {
        tag.set(field, "ignored");
      }
      final back = Id3v1Tag.parse(tag.bytes)!;
      expect(back.fields[TagField.title], "T" * 30);
      expect(back.fields[TagField.artist], "Ünï ?");
      expect(back.fields[TagField.year], "1999");
      expect(back.fields[TagField.track], "7");
      expect(back.fields[TagField.comment], "c" * 28);
      expect(back.fields[TagField.genre], "Rock");
      expect(back.entries.map((e) => e.name), contains("ID3v1 title"));

      tag.set(TagField.track, "0");
      expect(
        Id3v1Tag.parse(tag.bytes)!.fields.containsKey(TagField.track),
        isFalse,
      );
      tag
        ..set(TagField.genre, "")
        ..set(TagField.genre, "not a genre");
      expect(
        Id3v1Tag.parse(tag.bytes)!.fields.containsKey(TagField.genre),
        isFalse,
      );
    });

    test("only a 128-byte tag starting with TAG parses", () {
      expect(Id3v1Tag.parse(Uint8List(128)), isNull);
      expect(Id3v1Tag.parse(Uint8List(10)), isNull);
    });
  });

  group("tag model", () {
    test("shared fields combine what several files say", () {
      FileTags file(Map<TagField, String> fields, Set<TagField> editable) =>
          FileTags(
            format: TagFormat.mp3,
            tagTypes: const ["ID3v2.3"],
            fields: fields,
            raw: const [],
            editable: editable,
          );
      final a = file(
        {TagField.title: "Same", TagField.artist: "One"},
        {TagField.title, TagField.artist},
      );
      final b = file(
        {TagField.title: "Same", TagField.artist: "Two"},
        {TagField.title},
      );
      final c = file(const {}, {TagField.title});
      final shared = shareFields([a, b, c]);
      final title = shared[TagField.title]!;
      expect(title.value, "Same");
      expect(title.filled, 2);
      expect(title.total, 3);
      expect(title.partial, isTrue);
      expect(title.varies, isFalse);
      expect(shared[TagField.artist]!.varies, isTrue);
      expect(shared[TagField.artist]!.value, "");
      expect(shared[TagField.album]!.unsupported, isTrue);
      expect(a[TagField.album], "");
      expect(
        changesFor(b, {
          TagField.title: " New ",
          TagField.artist: "x",
          TagField.album: "y",
        }),
        {TagField.title: "New"},
      );
      expect(changesFor(b, {TagField.title: "Same"}), isEmpty);
    });

    test(
      "entries, edits, failures and unreadable files compare and describe",
      () {
        expect(const TagEntry("a", "b"), const TagEntry("a", "b"));
        expect(
          const TagEntry("a", "b").hashCode,
          const TagEntry("a", "b").hashCode,
        );
        expect(const TagEntry("a", "b") == const TagEntry("a", "c"), isFalse);
        expect("${const TagEntry("a", "b")}", "a=b");
        expect(const Id3Edit().isEmpty, isTrue);
        expect(const Id3Edit(includeV1: true).isEmpty, isFalse);
        expect(const Id3Edit(v2: {TagField.title: "x"}).isEmpty, isFalse);
        final unreadable = FileTags.unreadable(
          TagFormat.unknown,
          const TagFailure.problem(TagProblem.unsupportedFileType),
        );
        expect(unreadable.error!.english, "Unsupported file type");
        expect(unreadable.fields, isEmpty);
        const text = TagFailure.text("disk said no");
        expect(text.english, "disk said no");
        expect("$text", "disk said no");
        expect(text, const TagFailure.text("disk said no"));
        expect(text.hashCode, const TagFailure.text("disk said no").hashCode);
        expect(
          text == const TagFailure.problem(TagProblem.multiplexedOgg),
          isFalse,
        );
        for (final problem in TagProblem.values) {
          expect(TagFailure.problem(problem).english, isNotEmpty);
        }
        expect(const TagWriteException("t").message, "t");
        expect(
          const TagWriteException.problem(
            TagProblem.oggBlockTooLarge,
          ).toString(),
          "TagWriteException: Block too large for Ogg FLAC",
        );
        expect(tagFailureOf(const TagWriteException("w")).english, "w");
        expect(tagFailureOf(StateError("s")).english, contains("s"));
        expect(const StreamInfo().replayGain, isEmpty);
      },
    );
  });
}
