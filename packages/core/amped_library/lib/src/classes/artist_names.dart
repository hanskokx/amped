/// Splits an artist tag into the artists it credits.
abstract final class ArtistNames {
  /// Separators that are never part of an artist's name.
  static final _strong = RegExp(
    r"\s*(?:;|\bw\/|\b(?:feat(?:uring)?|ft)\b\.?)\s*",
    caseSensitive: false,
  );

  /// Separators that may also be part of a name, as in `Above & Beyond`.
  static final _soft = RegExp(
    r"\s*(?:,|&|\+|\/|•|\b(?:and|with|vs)\b\.?|"
    // A lone x, between spaces: "X-Men" and "Lil Nas X" keep theirs.
    r"(?<=\s)x(?=\s))\s*",
    caseSensitive: false,
  );

  static final _softWithoutAmpersand = RegExp(
    r"\s*(?:,|\+|\/|•|\b(?:and|with|vs)\b\.?|"
    r"(?<=\s)x(?=\s))\s*",
    caseSensitive: false,
  );

  /// The names in [artist], without repeats that differ only by
  /// capitalization. `&` separates only with [splitAmpersands]. A run of
  /// parts that [isArtist] accepts stays whole, the longest first.
  static List<String> split(
    String artist, {
    required bool splitAmpersands,
    bool Function(String run)? isArtist,
  }) {
    final names = <String>[];
    void add(String name) {
      final key = name.toLowerCase();
      if (name.isNotEmpty && !names.any((n) => n.toLowerCase() == key)) {
        names.add(name);
      }
    }

    for (final segment in artist.split(_strong)) {
      final text = segment.trim();
      final parts = _parts(text, splitAmpersands: splitAmpersands);
      var first = 0;
      while (first < parts.length) {
        var last = isArtist == null ? first : parts.length - 1;
        while (last > first &&
            !isArtist!(text.substring(parts[first].$1, parts[last].$2))) {
          last--;
        }
        add(text.substring(parts[first].$1, parts[last].$2));
        first = last + 1;
      }
    }
    return names;
  }

  /// The runs of two or more neighboring parts of [artist] that could each
  /// be one artist, as written in the tag, longest first.
  static List<String> candidates(
    String artist, {
    required bool splitAmpersands,
  }) => [
    for (final segment in artist.split(_strong))
      ..._runs(segment.trim(), splitAmpersands: splitAmpersands),
  ];

  static Iterable<String> _runs(
    String text, {
    required bool splitAmpersands,
  }) sync* {
    final parts = _parts(text, splitAmpersands: splitAmpersands);
    for (var length = parts.length; length > 1; length--) {
      for (var first = 0; first + length <= parts.length; first++) {
        yield text.substring(parts[first].$1, parts[first + length - 1].$2);
      }
    }
  }

  /// Where each name between the soft separators starts and ends.
  static List<(int, int)> _parts(
    String text, {
    required bool splitAmpersands,
  }) {
    final parts = <(int, int)>[];
    var start = 0;
    final separators = splitAmpersands ? _soft : _softWithoutAmpersand;
    for (final match in separators.allMatches(text)) {
      if (match.start > start) parts.add((start, match.start));
      start = match.end;
    }
    if (text.length > start) parts.add((start, text.length));
    return parts;
  }
}
