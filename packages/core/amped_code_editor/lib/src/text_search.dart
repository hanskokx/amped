import "package:flutter/widgets.dart";

/// The places [query] is written in [text], in order and not overlapping.
List<TextRange> findAll(String text, String query, {bool matchCase = false}) {
  if (query.isEmpty) return const [];
  final pattern = RegExp(RegExp.escape(query), caseSensitive: matchCase);
  return [
    for (final m in pattern.allMatches(text))
      TextRange(start: m.start, end: m.end),
  ];
}
