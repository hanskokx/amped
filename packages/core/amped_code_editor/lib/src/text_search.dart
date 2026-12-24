import "package:flutter/widgets.dart";

/// The pattern that finds [query]: the words as written, or a regular
/// expression when [regex] is set. Null where there is nothing to find or the
/// expression is not one.
RegExp? searchPattern(
  String query, {
  bool matchCase = false,
  bool regex = false,
}) {
  if (query.isEmpty) return null;
  try {
    return RegExp(
      regex ? query : RegExp.escape(query),
      caseSensitive: matchCase,
      multiLine: true,
    );
  } on FormatException {
    return null;
  }
}

/// The places [query] is found in [text], in order and not overlapping.
List<TextRange> findAll(
  String text,
  String query, {
  bool matchCase = false,
  bool regex = false,
}) => [
  for (final m
      in searchPattern(
            query,
            matchCase: matchCase,
            regex: regex,
          )?.allMatches(text) ??
          const <RegExpMatch>[])
    // A match of nothing, as `a*` has everywhere, is no place.
    if (m.end > m.start) TextRange(start: m.start, end: m.end),
];

/// [text] with every find of [query] replaced [by]. In a regular expression's
/// replacement `\$1` to `\$9` are its groups, `\$0` the whole find and `\$\$` a
/// dollar.
String replaceFound(
  String text,
  String query,
  String by, {
  bool matchCase = false,
  bool regex = false,
}) {
  final pattern = searchPattern(query, matchCase: matchCase, regex: regex);
  if (pattern == null) return text;
  return text.replaceAllMapped(pattern, (match) {
    if (match.end == match.start) return "";
    if (!regex) return by;
    return by.replaceAllMapped(_group, (g) {
      if (g[1] == r"$") return r"$";
      final index = int.parse(g[1]!);
      return index <= match.groupCount ? match[index] ?? "" : g[0]!;
    });
  });
}

final RegExp _group = RegExp(r"\$([$0-9])");
