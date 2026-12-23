import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_tags/amped_tags.dart";
import "package:flutter_test/flutter_test.dart";

List<int> _u32(int v) => [
  v >> 24 & 0xff,
  v >> 16 & 0xff,
  v >> 8 & 0xff,
  v & 0xff,
];

List<int> _box(String type, List<int> payload) => [
  ..._u32(8 + payload.length),
  ...latin1.encode(type),
  ...payload,
];

List<int> _item(String name, int type, List<int> value) =>
    _box(name, _box("data", [..._u32(type), 0, 0, 0, 0, ...value]));

List<int> _track(String handler) => _box(
  "trak",
  _box(
    "mdia",
    _box("hdlr", [..._u32(0), ..._u32(0), ...latin1.encode(handler)]),
  ),
);

/// An EBML element with a one-byte size, or an eight-byte one when large.
List<int> _el(int id, List<int> payload) => [
  for (var shift = 24; shift >= 0; shift -= 8)
    if (id >> shift > 0) id >> shift & 0xff,
  if (payload.length < 127)
    0x80 | payload.length
  else ...[
    0x01,
    0,
    0,
    0,
    ..._u32(payload.length),
  ],
  ...payload,
];

List<int> _uint(int id, int value) =>
    _el(id, [..._u32(value >> 32), ..._u32(value)]);

List<int> _atom(int seconds, String name, {bool hidden = false}) => _el(0xb6, [
  ..._uint(0x91, seconds * 1000000000),
  if (hidden) ..._uint(0x98, 1),
  if (name.isNotEmpty) ..._el(0x80, _el(0x85, utf8.encode(name))),
]);

/// A Matroska file whose chapters are behind its picture, found through the
/// seek head.
List<int> _mkv(List<int> atoms) {
  final chapters = _el(0x1043a770, _el(0x45b9, atoms));
  final cluster = _el(0x1f43b675, List.filled(300, 0));
  List<int> seekHead(int position) => _el(
    0x114d9b74,
    _el(0x4dbb, [
      ..._el(0x53ab, [0x10, 0x43, 0xa7, 0x70]),
      ..._uint(0x53ac, position),
    ]),
  );
  final head = seekHead(seekHead(0).length + cluster.length);
  return [
    ..._el(0x1a45dfa3, _el(0x4282, latin1.encode("matroska"))),
    ..._el(0x18538067, [...head, ...cluster, ...chapters]),
  ];
}

const _movie = """
\uFEFF<?xml version="1.0" encoding="utf-8"?>
<movie>
  <title>Solo: A Star Wars Story</title>
  <plot>Han meets Chewbacca.</plot>
  <tagline>Never tell him the odds.</tagline>
  <year>2018</year>
  <director>Ron Howard</director>
  <writer>Lawrence Kasdan</writer>
  <writer>Jonathan Kasdan</writer>
  <genre>Science Fiction</genre>
  <genre>Adventure</genre>
  <studio>Lucasfilm Ltd.</studio>
  <rating>6.557</rating>
  <mpaa>PG-13</mpaa>
  <actor><name>Alden Ehrenreich</name><role>Han Solo</role></actor>
  <actor><name>Woody Harrelson</name></actor>
</movie>
https://www.themoviedb.org/movie/348350
""";

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync("video"));
  tearDown(() => dir.deleteSync(recursive: true));

  String file(String name, List<int> bytes) {
    final file = File("${dir.path}/$name")
      ..createSync(recursive: true)
      ..writeAsBytesSync(Uint8List.fromList(bytes));
    return file.path;
  }

  String text(String name, String content) => file(name, utf8.encode(content));

  test("a movie is read from the movie.nfo beside it", () {
    text("movie.nfo", _movie);
    final video = readVideo(file("Solo.mkv", [0]))!;
    expect(video.title, "Solo: A Star Wars Story");
    expect(video.plot, "Han meets Chewbacca.");
    expect(video.tagline, "Never tell him the odds.");
    expect(video.year, "2018");
    expect(video.director, "Ron Howard");
    expect(video.writers, "Lawrence Kasdan, Jonathan Kasdan");
    expect(video.genre, "Science Fiction, Adventure");
    expect(video.studio, "Lucasfilm Ltd.");
    expect(video.rating, "6.6");
    expect(video.certificate, "PG-13");
    expect(video.cast, "Alden Ehrenreich (Han Solo)\nWoody Harrelson");
    expect(video.show, isNull);
  });

  test("an episode takes its show from the folder above", () {
    text("tvshow.nfo", "<tvshow><title>Andor</title></tvshow>");
    text("Season 1/e1.nfo", """
<episodedetails>
  <title>Kassa</title><season>1</season><episode>1</episode>
  <aired>2022-09-21</aired>
</episodedetails>""");
    final video = readVideo(file("Season 1/e1.mkv", [0]))!;
    expect(video.show, "Andor");
    expect(video.season, "1");
    expect(video.episode, "1");
    expect(video.title, "Kassa");
    expect(video.aired, "2022-09-21");
  });

  test("an MP4 with a picture falls back to its own tags", () {
    final path = file("e.mp4", [
      ..._box("ftyp", [...latin1.encode("isom"), ..._u32(0)]),
      ..._box("moov", [
        ..._track("vide"),
        ..._box(
          "udta",
          _box("meta", [
            ..._u32(0),
            ..._box("hdlr", List.filled(25, 0)),
            ..._box("ilst", [
              ..._item("tvsh", 1, utf8.encode("Andor")),
              ..._item("tvsn", 21, _u32(1)),
              ..._item("tves", 21, _u32(2)),
              ..._item("©nam", 1, utf8.encode("That Would Be Me")),
              ..._item("desc", 1, utf8.encode("Cassian hides.")),
              ..._item("©day", 1, utf8.encode("2022-09-21")),
            ]),
          ]),
        ),
      ]),
    ]);
    final video = readVideo(path)!;
    expect(video.show, "Andor");
    expect(video.season, "1");
    expect(video.episode, "2");
    expect(video.title, "That Would Be Me");
    expect(video.plot, "Cassian hides.");
    expect(video.year, "2022");
  });

  test("an MP4 with no picture is not a video", () {
    final path = file("song.mp4", [
      ..._box("ftyp", [...latin1.encode("M4A "), ..._u32(0)]),
      ..._box("moov", _track("soun")),
    ]);
    expect(readVideo(path), isNull);
  });

  test("an .nfo that is not XML is passed over", () {
    text("movie.nfo", "RELEASE NOTES <movie> of the year");
    final video = readVideo(file("a.avi", [0]))!;
    expect(video.title, isNull);
    expect(video.plot, isNull);
  });

  test("Matroska chapters are found through the seek head", () {
    final path = file(
      "a.mkv",
      _mkv([
        ..._atom(0, "Opening"),
        ..._atom(5, "Secret", hidden: true),
        ..._atom(3725, ""),
      ]),
    );
    expect(readVideo(path)!.chapters, const [
      Chapter(start: Duration.zero, title: "Opening"),
      Chapter(start: Duration(seconds: 3725), title: ""),
    ]);
  });

  test("a poster named for the file comes before the folder's", () {
    file("folder.jpg", [1]);
    final path = file("a.mkv", [0]);
    expect(readVideo(path)!.poster, [1]);
    file("a-poster.jpg", [2]);
    expect(readVideo(path)!.poster, [2]);
  });
}
