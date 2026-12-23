/// Reads the season and episode numbers from the names TV files and folders
/// commonly have.
library;

RegExp _pattern(String source) => RegExp(source, caseSensitive: false);

const _seasonWord = "(?:season|series|staffel|saison|temporada)";
const _episodeWord = "(?:episode|ep|folge|episodio|épisode)";

/// Not inside a word or a longer number. An underscore separates words.
const _start = "(?<![a-z0-9])";
const _end = "(?![a-z0-9])";

/// `Season 2`, `S02`, `Series 2 (2019)` or `Specials`.
final _seasonFolder = _pattern(
  "^(?:(?:$_seasonWord[ ._-]*(\\d{1,4})|s(\\d{1,2}))(?:[ ._-]*[\\(\\[-].*)?|specials)\$",
);

/// A folder that names the show and one season, such as `Lost Season 2` or
/// `Lost.S02.1080p`.
final _showSeasonFolder = _pattern(
  "^(.+?)[ ._-]+(?:$_seasonWord[ ._-]*(\\d{1,4})|s(\\d{1,2}))(?:[ ._\\-\\(\\[].*)?\$",
);

/// What a folder's name says about a season: its number, and the show's name
/// when the folder names both.
({int season, String? show})? seasonOfFolder(String name) {
  if (_seasonFolder.firstMatch(name) case final match?) {
    final number = match.group(1) ?? match.group(2);
    // Specials are season 0.
    return (season: int.parse(number ?? "0"), show: null);
  }
  if (_showSeasonFolder.firstMatch(name) case final match?) {
    return (
      season: int.parse(match.group(2) ?? match.group(3)!),
      show: cleanName(match.group(1)!),
    );
  }
  return null;
}

/// The schemes that say which episode a file is, the surest first: each with
/// its season in the first group (when it has one) and its number last.
final _numbered = [
  // S02E05, s2.e5, S02E05E06, S02E05-06.
  _pattern(
    "${_start}s(\\d{1,2})[ ._-]?(?:ep|e)(\\d{1,3})(?:[ ._-]?e\\d{1,3}|-\\d{2,3}(?!\\d))*(?!\\d)",
  ),
  // 2x05.
  _pattern("$_start(\\d{1,2})x(\\d{1,3})$_end"),
  // Season 2 Episode 5.
  _pattern(
    "$_start$_seasonWord[ ._-]*(\\d{1,2})[ ._,-]*$_episodeWord[ ._-]*(\\d{1,3})$_end",
  ),
];

/// 2024-03-15, for shows that are named by the day.
final _dated = _pattern(
  r"(?<!\d)((?:19|20)\d\d)[ ._-](0[1-9]|1[0-2])[ ._-](0[1-9]|[12]\d|3[01])(?!\d)",
);

/// The schemes that only number the episode, the surest first.
final _unseasoned = [
  // Episode 5, Ep05, E05.
  _pattern("$_start(?:$_episodeWord[ ._-]*|e)(\\d{1,3})$_end"),
  // 5of6.
  _pattern("$_start(\\d{1,2})[ ._]?of[ ._]?\\d{1,2}$_end"),
  // 05 - Title, 05. Title, 05.
  _pattern(r"^(\d{1,3})(?=$|\s*[-.]\s|_|\.(?!\d))"),
  // Show - 012, as anime is numbered; a year is not an episode.
  _pattern(r" - (?!(?:19|20)\d\d\b)(\d{2,4})(?:v\d)?(?=$|\s*[\[\(])"),
];

/// The episode a file's [stem] names.
class EpisodeName {
  const EpisodeName({
    required this.season,
    required this.number,
    required this.before,
    required this.title,
  });

  /// Null when the name says nothing about the season.
  final int? season;
  final int? number;

  /// What comes before the numbering, where a file name has the show's name.
  final String before;

  /// What comes after it, without the release tags; empty when nothing does.
  final String title;
}

/// Reads [stem], a file name without its extension. [folderSeason] is the
/// season the file's folder says it is of, which tells whether `205` is the
/// fifth episode of the second season.
EpisodeName episodeName(String stem, {int? folderSeason}) {
  EpisodeName found(RegExpMatch match, int? season, int number) => EpisodeName(
    season: season,
    number: number,
    before: cleanName(stem.substring(0, match.start)),
    title: _titleOf(stem.substring(match.end)),
  );

  for (final pattern in _numbered) {
    if (pattern.firstMatch(stem) case final match?) {
      return found(match, int.parse(match[1]!), int.parse(match[2]!));
    }
  }
  if (_dated.firstMatch(stem) case final match?) {
    return found(
      match,
      int.parse(match[1]!),
      int.parse(match[2]!) * 100 + int.parse(match[3]!),
    );
  }
  if (folderSeason != null && folderSeason > 0) {
    final compact = _pattern("$_start$folderSeason(\\d\\d)$_end");
    if (compact.firstMatch(stem) case final match?) {
      return found(match, folderSeason, int.parse(match[1]!));
    }
  }
  for (final pattern in _unseasoned) {
    if (pattern.firstMatch(stem) case final match?) {
      return found(match, null, int.parse(match[1]!));
    }
  }
  return const EpisodeName(season: null, number: null, before: "", title: "");
}

final _bracketed = RegExp(r"\[[^\]]*\]|\([^)]*\)|\{[^}]*\}");

final _releaseTag = _pattern(
  "$_start(?:480p|576p|720p|1080p|2160p|4k|web[ ._-]?dl|webrip|blu-?ray|bdrip|hdtv|dvdrip|x26[45]|h[ .]?26[45]|hevc)$_end",
);

final _punctuation = RegExp(r"^[ ._-]+|[ ._-]+$");

/// [text] as a name: without bracketed tags and the punctuation around it,
/// and with dots and underscores read as spaces where it has none.
String cleanName(String text) {
  final name = text.replaceAll(_bracketed, "").replaceAll(_punctuation, "");
  return name.contains(" ")
      ? name.trim()
      : name.replaceAll(RegExp("[._]"), " ").trim();
}

String _titleOf(String rest) {
  // Brackets first: a tag inside them must not leave half of them behind.
  final plain = rest.replaceAll(_bracketed, "");
  final tag = _releaseTag.firstMatch(plain);
  return cleanName(tag == null ? plain : plain.substring(0, tag.start));
}
