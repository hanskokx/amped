import "package:meta/meta.dart";

/// A film a search found: what Amped shows for a disc once it is chosen.
@immutable
class MovieMatch {
  const MovieMatch({
    required this.title,
    this.year,
    this.description,
    this.summary,
    this.thumbnail,
    this.pageUrl,
  });

  factory MovieMatch.fromJson(Map<String, Object?> json) => MovieMatch(
    title: json["title"] as String? ?? "",
    year: json["year"] as int?,
    description: json["description"] as String?,
    summary: json["summary"] as String?,
    thumbnail: json["thumbnail"] as String?,
    pageUrl: json["pageUrl"] as String?,
  );

  /// The film's name, without the "(1999 film)" the encyclopedia adds.
  final String title;

  /// The year it came out, when the search said.
  final int? year;

  /// A short line about it ("1999 science fiction action film").
  final String? description;

  /// The start of its article.
  final String? summary;

  /// The address of a small picture, usually the poster.
  final String? thumbnail;

  /// The address of its article.
  final String? pageUrl;

  Map<String, Object?> toJson() => {
    "title": title,
    "year": year,
    "description": description,
    "summary": summary,
    "thumbnail": thumbnail,
    "pageUrl": pageUrl,
  };

  @override
  bool operator ==(Object other) =>
      other is MovieMatch && other.title == title && other.year == year;

  @override
  int get hashCode => Object.hash(title, year);
}

/// The words of a DVD's volume label that mean nothing about the film.
const _genericLabels = {
  "dvd",
  "dvdvideo",
  "dvd video",
  "video",
  "video ts",
  "disc",
  "disk",
  "movie",
  "untitled",
  "no name",
  "noname",
  "unnamed",
  "new volume",
  "cdrom",
  "dvdrom",
  "dvd rom",
};

final _discMarker = RegExp(
  r"\s+(?:d(?:isc|isk)?\s*\d+|cd\s*\d+|dvd\s*\d*|ws|fs|pal|ntsc|r\d)$",
  caseSensitive: false,
);

/// What a volume label says about the film, ready to search: underscores
/// and dots become spaces, a trailing disc number or format is dropped, and a
/// label in capitals is written as a title. Null when the label says nothing
/// ("DVD_VIDEO").
String? titleFromLabel(String label) {
  var text = label.replaceAll(RegExp(r"[_.]+"), " ").trim();
  text = text.replaceAll(RegExp(r"\s+"), " ");
  var previous = "";
  while (previous != text) {
    previous = text;
    text = text.replaceFirst(_discMarker, "").trim();
  }
  final lower = text.toLowerCase();
  if (text.isEmpty ||
      _genericLabels.contains(lower) ||
      RegExp(r"^(?:disc|disk|dvd|video)\s*\d*$").hasMatch(lower)) {
    return null;
  }
  if (text == text.toUpperCase() && text != text.toLowerCase()) {
    text = text
        .split(" ")
        .map(
          (word) => word.isEmpty
              ? word
              : "${word[0]}${word.substring(1).toLowerCase()}",
        )
        .join(" ");
  }
  return text;
}

String _normalize(String text) =>
    text.toLowerCase().replaceAll(RegExp(r"[^a-z0-9]"), "");

/// The film among [matches] that [query] names, when there is exactly one
/// whose title is the query (ignoring case and punctuation). More than one
/// ("Dune" of 1984 and of 2021) or none is no confident answer: the user
/// picks, so a wrong title is never shown on a guess.
MovieMatch? confidentMatch(String query, List<MovieMatch> matches) {
  final wanted = _normalize(query);
  if (wanted.isEmpty) return null;
  final same = [
    for (final match in matches)
      if (_normalize(match.title) == wanted) match,
  ];
  return same.length == 1 ? same.single : null;
}
