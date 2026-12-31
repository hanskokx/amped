import "dart:convert";
import "dart:io";
import "dart:isolate";
import "dart:typed_data";

import "package:xml/xml.dart";

import "audiobook_info.dart";
import "mkv_chapters.dart";
import "mp4_chapters.dart";
import "tag_bytes.dart";
import "tag_io.dart";
import "video_probe.dart";

/// What is known about a movie or an episode. Plain data, so it can cross
/// isolates. A field nothing names is null.
class VideoInfo {
  const VideoInfo({
    this.show,
    this.season,
    this.episode,
    this.title,
    this.aired,
    this.year,
    this.tagline,
    this.plot,
    this.director,
    this.writers,
    this.cast,
    this.studio,
    this.genre,
    this.rating,
    this.certificate,
    this.chapters = const [],
    this.poster,
    this.duration,
    this.resolution,
  });

  /// The series of an episode; null for a movie.
  final String? show;
  final String? season;
  final String? episode;
  final String? title;

  /// The day an episode was first shown.
  final String? aired;
  final String? year;
  final String? tagline;
  final String? plot;
  final String? director;
  final String? writers;

  /// One actor a line, with the part they play.
  final String? cast;
  final String? studio;
  final String? genre;
  final String? rating;

  /// The age rating, such as PG-13.
  final String? certificate;
  final List<Chapter> chapters;

  /// The bytes of the poster beside the file, else of its own cover.
  final Uint8List? poster;

  /// How long the video runs, read from the file itself.
  final Duration? duration;

  /// The picture's pixel size, read from the file itself.
  final VideoSize? resolution;
}

/// What is known about the video at [path], from the `.nfo` beside it (as
/// Kodi and Jellyfin write them), else from its MP4 tags; with its chapters
/// and poster. Null when it is an MP4 with no picture, which is just sound.
VideoInfo? readVideo(String path) {
  var tags = const <String, String>{};
  var chapters = const <Chapter>[];
  Uint8List? cover;
  VideoProbe probe = (length: null, size: null);
  try {
    final raf = File(path).openSync();
    try {
      if (hasAscii(readAt(raf, 0, 12), 4, "ftyp")) {
        if (!_hasPicture(raf, 0, raf.lengthSync(), 0)) return null;
        final file = readFileTags(path);
        tags = {
          for (final entry in file.raw) entry.name: entry.value,
        };
        cover = readFilePictures(path).pictures.firstOrNull?.data;
        chapters = readMp4Chapters(raf);
        probe = probeMp4(raf);
      } else {
        chapters = readMkvChapters(raf);
        probe = probeMkv(raf);
      }
    } finally {
      raf.closeSync();
    }
  } on FileSystemException {
    // What is beside the file may still be readable.
  }

  String? tag(List<String> names) {
    for (final name in names) {
      if (tags[name]?.trim() case final value? when value.isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  final file = File(path);
  final folder = file.parent.path;
  final name = file.uri.pathSegments.last;
  final dot = name.lastIndexOf(".");
  final stem = "$folder/${dot < 0 ? name : name.substring(0, dot)}";

  final nfo =
      _nfo("$stem.nfo", const ["movie", "episodedetails"]) ??
      _nfo("$folder/movie.nfo", const ["movie"]);

  String? text(String element) {
    final found = nfo?.getElement(element)?.innerText.trim();
    return found == null || found.isEmpty ? null : found;
  }

  String? all(String element) {
    final values = [
      for (final found in nfo?.findElements(element) ?? <XmlElement>[])
        if (found.innerText.trim() case final value when value.isNotEmpty)
          value,
    ];
    return values.isEmpty ? null : values.join(", ");
  }

  final actors = [
    for (final actor in nfo?.findElements("actor") ?? <XmlElement>[])
      if (actor.getElement("name")?.innerText.trim() case final name?
          when name.isNotEmpty)
        switch (actor.getElement("role")?.innerText.trim()) {
          final role? when role.isNotEmpty => "$name ($role)",
          _ => name,
        },
  ].take(_maxCast);

  final episode = nfo?.name.local == "episodedetails";
  final show =
      text("showtitle") ??
      (episode
          ? (_nfo("$folder/tvshow.nfo", const ["tvshow"]) ??
                    _nfo(
                      "${file.parent.parent.path}/tvshow.nfo",
                      const ["tvshow"],
                    ))
                ?.getElement("title")
                ?.innerText
                .trim()
          : null) ??
      tag(const ["tvsh"]);

  final rating = double.tryParse(
    text("rating") ??
        nfo
            ?.getElement("ratings")
            ?.getElement("rating")
            ?.getElement("value")
            ?.innerText
            .trim() ??
        "",
  );
  final date = tag(const ["©day"]);

  return VideoInfo(
    show: show,
    season: text("season") ?? tag(const ["tvsn"]),
    episode: text("episode") ?? tag(const ["tves"]),
    title: text("title") ?? tag(const ["©nam"]),
    aired: text("aired"),
    year:
        text("year") ??
        (date == null ? null : RegExp(r"^\d{4}").stringMatch(date)),
    tagline: text("tagline"),
    plot: text("plot") ?? tag(const ["ldes", "©des", "desc"]),
    director: all("director"),
    writers: all("writer") ?? all("credits"),
    cast: actors.isEmpty ? null : actors.join("\n"),
    studio: all("studio"),
    genre: all("genre") ?? tag(const ["©gen"]),
    rating: rating == null || rating <= 0 ? null : rating.toStringAsFixed(1),
    certificate: text("mpaa"),
    chapters: chapters,
    poster: _poster(stem, folder) ?? cover,
    duration: probe.length,
    resolution: probe.size,
  );
}

/// [readVideo] in a background isolate.
Future<VideoInfo?> readVideoInBackground(String path) =>
    Isolate.run(() => readVideo(path));

const int _maxCast = 12;
const int _maxNfo = 4 * 1024 * 1024;
const int _maxPoster = 16 * 1024 * 1024;

/// The first of the [roots] element in the `.nfo` at [path]. Text around the
/// XML, such as the address Kodi allows after it, is passed over; so is a
/// file that is not XML at all.
XmlElement? _nfo(String path, List<String> roots) {
  try {
    final file = File(path);
    if (!file.existsSync() || file.lengthSync() > _maxNfo) return null;
    final text = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
    for (final root in roots) {
      final from = text.indexOf("<$root>");
      final end = "</$root>";
      final to = text.indexOf(end, from < 0 ? 0 : from);
      if (from < 0 || to < 0) continue;
      return XmlDocument.parse(
        text.substring(from, to + end.length),
      ).rootElement;
    }
    return null;
  } on FileSystemException {
    return null;
  } on XmlException {
    return null;
  }
}

Uint8List? _poster(String stem, String folder) {
  for (final path in [
    "$stem-poster.jpg",
    "$stem-poster.png",
    "$stem-thumb.jpg",
    "$folder/poster.jpg",
    "$folder/poster.png",
    "$folder/folder.jpg",
  ]) {
    try {
      final file = File(path);
      if (file.existsSync() && file.lengthSync() <= _maxPoster) {
        return file.readAsBytesSync();
      }
    } on FileSystemException {
      // The next one may do.
    }
  }
  return null;
}

/// Whether a track of the MP4 in [raf] is a picture (its handler is `vide`).
bool _hasPicture(RandomAccessFile raf, int start, int end, int depth) {
  var at = start;
  while (at + 8 <= end) {
    final head = readAt(raf, at, 16);
    if (head.length < 8) return false;
    var size = u32be(head, 0);
    var headSize = 8;
    if (size == 1) {
      if (head.length < 16) return false;
      size = u32be(head, 8) * 0x100000000 + u32be(head, 12);
      headSize = 16;
    } else if (size == 0) {
      size = end - at;
    }
    if (size < headSize || size > end - at) return false;
    const path = ["moov", "trak", "mdia"];
    final type = String.fromCharCodes(head, 4, 8);
    if (depth < path.length && type == path[depth]) {
      if (_hasPicture(raf, at + headSize, at + size, depth + 1)) return true;
    } else if (depth == path.length && type == "hdlr") {
      if (hasAscii(readAt(raf, at + headSize, 12), 8, "vide")) return true;
    }
    at += size;
  }
  return false;
}
