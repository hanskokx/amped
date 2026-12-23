import "dart:convert";
import "dart:io";
import "dart:isolate";

import "mp4_chapters.dart";
import "tag_io.dart";

/// A chapter of a book: where it starts and what it is called.
class Chapter {
  const Chapter({required this.start, required this.title});

  final Duration start;
  final String title;

  @override
  bool operator ==(Object other) =>
      other is Chapter && other.start == start && other.title == title;

  @override
  int get hashCode => Object.hash(start, title);
}

/// What one file of an audiobook says about its book. Plain data, so it can
/// cross isolates. A field nothing names is null.
class AudiobookInfo {
  const AudiobookInfo({
    this.book,
    this.title,
    this.author,
    this.narrator,
    this.series,
    this.part,
    this.disc,
    this.year,
    this.genre,
    this.publisher,
    this.description,
    this.chapters = const [],
  });

  final String? book;

  /// The file's own title, when it is not just the book's.
  final String? title;
  final String? author;
  final String? narrator;
  final String? series;

  /// The track and disc numbers of a book in several files.
  final String? part;
  final String? disc;
  final String? year;
  final String? genre;
  final String? publisher;
  final String? description;
  final List<Chapter> chapters;
}

/// The book the file at [path] is part of, or null when it is not an
/// audiobook: an M4B, a file that calls itself one (by its genre or media
/// type), one with an Audiobookshelf `metadata.json` beside it, or any file
/// [inAudiobookFolder]. `metadata.json` is believed before the file's tags.
AudiobookInfo? readAudiobook(String path, {bool inAudiobookFolder = false}) {
  final tags = readFileTags(path);
  final beside = _Sidecar.beside(path);
  final sidecar =
      beside != null &&
          beside.isAbout(path, [
            tags.fields[TagField.album],
            tags.fields[TagField.title],
          ])
      ? beside
      : null;

  /// The first raw tag item with one of [names], which are matched as MP4
  /// atom names and freeform names, ignoring case.
  String? item(List<String> names) {
    for (final name in names) {
      final wanted = name.toLowerCase();
      for (final entry in tags.raw) {
        if (entry.name.toLowerCase() == wanted) {
          if (_clean(entry.value) case final value?) return value;
        }
      }
    }
    return null;
  }

  String? field(TagField field) => _clean(tags.fields[field]);

  final genre = field(TagField.genre);
  final isBook =
      inAudiobookFolder ||
      sidecar != null ||
      path.toLowerCase().endsWith(".m4b") ||
      // iTunes' media type 2.
      item(const ["stik"]) == "2" ||
      (genre != null &&
          RegExp("audio ?book|spoken", caseSensitive: false).hasMatch(genre));
  if (!isBook) return null;

  final book = sidecar?.title ?? field(TagField.album) ?? field(TagField.title);
  final title = field(TagField.title);
  final comment = field(TagField.comment);
  final readBy = comment == null
      ? null
      : RegExp(
          r"^\s*(?:read|narrated) by:?\s+([^\n.;]+)\.?\s*$",
          caseSensitive: false,
        ).firstMatch(comment)?.group(1)?.trim();

  final series = item(const ["SERIES", "©mvn"]);
  final seriesPart = item(const ["SERIES-PART", "©mvi"]);

  final part = field(TagField.track);
  final disc = field(TagField.disc);

  var chapters = const <Chapter>[];
  if (tags.format == TagFormat.mp4) {
    try {
      final raf = File(path).openSync();
      try {
        chapters = readMp4Chapters(raf);
      } finally {
        raf.closeSync();
      }
    } on FileSystemException {
      // The rest of the book is still worth showing.
    }
  }

  return AudiobookInfo(
    book: book,
    title: title == book ? null : title,
    author:
        sidecar?.authors ??
        field(TagField.artist) ??
        field(TagField.albumArtist),
    narrator:
        sidecar?.narrators ??
        item(const ["©nrt", "narrator"]) ??
        field(TagField.composer) ??
        readBy,
    series:
        sidecar?.series ??
        (series == null || seriesPart == null
            ? series
            : "$series #$seriesPart"),
    // A lone "0" or "1/1" says nothing.
    part: part == "0" || part == "1/1" ? null : part,
    disc: disc == "0" || disc == "1/1" ? null : disc,
    year: sidecar?.year ?? field(TagField.year),
    genre: genre ?? sidecar?.genres,
    publisher:
        sidecar?.publisher ??
        field(TagField.publisher) ??
        item(const ["©pub", "publisher"]),
    description: _plain(
      sidecar?.description ??
          item(const ["ldes", "©des", "desc"]) ??
          (readBy == null ? comment : null),
    ),
    chapters: chapters.isNotEmpty ? chapters : sidecar?.chapters ?? const [],
  );
}

/// [readAudiobook] in a background isolate.
Future<AudiobookInfo?> readAudiobookInBackground(
  String path, {
  bool inAudiobookFolder = false,
}) => Isolate.run(
  () => readAudiobook(path, inAudiobookFolder: inAudiobookFolder),
);

String? _clean(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

/// [text] without the HTML that store descriptions come with.
String? _plain(String? text) {
  if (text == null) return null;
  const entities = {
    "&amp;": "&",
    "&lt;": "<",
    "&gt;": ">",
    "&quot;": '"',
    "&#39;": "'",
    "&apos;": "'",
    "&nbsp;": " ",
  };
  return _clean(
    text
        .replaceAll(
          RegExp(r"</p\s*>|<br\s*/?>", caseSensitive: false),
          "\n\n",
        )
        .replaceAll(RegExp("<[^>]*>"), "")
        .replaceAllMapped(
          RegExp("&[a-z]+;|&#39;"),
          (match) => entities[match[0]] ?? match[0]!,
        )
        .replaceAll(RegExp(r"\n{3,}"), "\n\n"),
  );
}

/// The `metadata.json` Audiobookshelf keeps in a book's folder.
class _Sidecar {
  const _Sidecar(this._json);

  final Map<String, Object?> _json;

  /// The largest one read: a larger one is something else.
  static const int _maxSize = 4 * 1024 * 1024;

  /// The one beside [path], or null when there is none that describes a book.
  static _Sidecar? beside(String path) {
    try {
      final file = File("${File(path).parent.path}/metadata.json");
      if (!file.existsSync() || file.lengthSync() > _maxSize) return null;
      final json = jsonDecode(file.readAsStringSync());
      return json is Map<String, Object?> &&
              (json["authors"] is List || json["narrators"] is List)
          ? _Sidecar(json)
          : null;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  String? _text(String key) => switch (_json[key]) {
    final String value => _clean(value),
    _ => null,
  };

  String? _list(String key, {int? most}) => switch (_json[key]) {
    final List<Object?> values => _clean(
      values.whereType<String>().take(most ?? values.length).join(", "),
    ),
    _ => null,
  };

  /// Whether this is about the file at [path], tagged with [names]. A folder
  /// that holds several M4B or M4A files can be a series with one
  /// `metadata.json`, so there a name has to start with its title. MP3 books
  /// are commonly many files, and are taken as one.
  bool isAbout(String path, List<String?> names) {
    bool m4(String name) => RegExp(
      r"\.m4[ab]$",
      caseSensitive: false,
    ).hasMatch(name);
    final wanted = title;
    if (wanted == null || !m4(path)) return true;
    try {
      final others = File(path).parent.listSync().where(
        (other) =>
            m4(other.path) &&
            !other.path.split(RegExp(r"[/\\]")).last.startsWith("._"),
      );
      if (others.length < 2) return true;
    } on FileSystemException {
      return true;
    }
    String bare(String text) => text.toLowerCase().replaceAll(
      RegExp(r"[^\p{L}\p{N}]", unicode: true),
      "",
    );
    return names.nonNulls.any((name) => bare(name).startsWith(bare(wanted)));
  }

  String? get title => _text("title");
  String? get authors => _list("authors");
  String? get narrators => _list("narrators");

  /// The first one: the others are other editions and orderings of it.
  String? get series => _list("series", most: 1);
  String? get year => _text("publishedYear");
  String? get publisher => _text("publisher");
  String? get description => _text("description");

  /// The first few: these lists run to dozens of tags.
  String? get genres => _list("genres", most: 3);

  List<Chapter> get chapters => [
    if (_json["chapters"] case final List<Object?> chapters)
      for (final chapter in chapters)
        if (chapter case {
          "start": final num start,
          "title": final String title,
        })
          Chapter(
            start: Duration(milliseconds: (start * 1000).round()),
            title: title,
          ),
  ];
}
