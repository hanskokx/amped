import "dart:io";

/// What a file name template can stand for, each written as `{code}`.
enum RipToken {
  /// The album's artist.
  artist("artist"),
  album("album"),
  year("year"),

  /// The track's number, two digits.
  track("track"),
  title("title"),

  /// The track's own artist, for a compilation.
  trackArtist("track artist"),

  /// What the file name ends in: "mp3", "flac" or "wav".
  type("type"),

  /// An MP3's quality, such as "V2" or "320 kbps"; a lossless file has none.
  quality("quality");

  const RipToken(this.code);

  /// The name between the braces.
  final String code;

  /// The token as a template writes it.
  String get placeholder => "{$code}";
}

/// The names a template gives one track: its folders, outermost first, then
/// the file name without its extension.
///
/// `/` or `\` in [template] starts a folder. A token with no value takes the
/// brackets and the separator around it along, and a folder left empty is left
/// out. Every name is safe to give a file, so none leaves the folder ripped to.
List<String> renderRipTemplate(
  String template,
  Map<RipToken, String?> values,
) {
  final names = [
    for (final part in template.split(RegExp(r"[/\\]")))
      ?_renderName(part, values),
  ];
  if (names.isNotEmpty) return names;
  return [
    _renderName("{track} - {title}", values) ?? "_",
  ];
}

/// Stands for a token with no value while the text around it is tidied.
const _missing = "\x00";

final _emptyBrackets = RegExp(
  r"\([\s\x00\-–—_,.]*\x00[\s\x00\-–—_,.]*\)"
  r"|\[[\s\x00\-–—_,.]*\x00[\s\x00\-–—_,.]*\]",
);
final _separatorBefore = RegExp(r"\s*[\-–—_,.]+\s*\x00");
final _separatorAfter = RegExp(r"\x00\s*[\-–—_,.]+\s*");
final _placeholder = RegExp(r"\x01(\d)");

/// One name of [renderRipTemplate], or null when nothing is left of it.
String? _renderName(String part, Map<RipToken, String?> values) {
  // The values go in last, so that tidying never touches them.
  var name = part;
  for (final token in RipToken.values) {
    final value = values[token]?.trim();
    name = name.replaceAll(
      token.placeholder,
      value == null || value.isEmpty ? _missing : "\x01${token.index}",
    );
  }
  if (name.contains(_missing)) {
    name = name.replaceAll(_emptyBrackets, _missing);
    // Each missing value takes one separator: the one before it, or else the
    // one after it, so that what stood on both sides stays apart.
    while (name.contains(_missing)) {
      final gap = [_separatorBefore, _separatorAfter].firstWhere(
        (pattern) => pattern.hasMatch(name),
        orElse: () => RegExp(_missing),
      );
      name = name.replaceFirst(gap, "");
    }
    name = name.replaceAll(RegExp(r"\s{2,}"), " ");
  }
  name = name.replaceAllMapped(
    _placeholder,
    (match) => values[RipToken.values[int.parse(match[1]!)]]!.trim(),
  );
  name = name.trim();
  return name.isEmpty ? null : cleanFileName(name);
}

/// [name] without what a file name can't hold.
String cleanFileName(String name) {
  final clean = name
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), "_")
      .trim()
      .replaceAll(RegExp(r"^\.+"), "")
      .trim();
  return clean.isEmpty ? "_" : clean;
}

/// [path] with this system's separator between its folders, to be shown. A
/// template reads either one.
String platformPath(String path) =>
    path.replaceAll("/", Platform.pathSeparator);
