/// Sets out a skin's XML: two spaces of indentation for each element a line is
/// inside, and two more for the later lines of a tag.
///
/// Only the indentation, trailing space, runs of blank lines (at most one is
/// kept) and line ends (they become `\n`) change. Lines stay where they are,
/// and the later lines of a comment and of a quoted value are kept as they are.
String formatXml(String source) {
  final text = source.replaceAll("\r\n", "\n").replaceAll("\r", "\n");
  final tokens = _markup.allMatches(text).toList();
  final lines = <String>[];
  var depth = 0;
  var at = 0;
  var next = 0;
  // Whether [offset] is inside a quoted value of a tag.
  bool quoted(int offset) {
    for (var i = next; i < tokens.length && tokens[i].start < offset; i++) {
      final tag = tokens[i][0]!;
      if (tokens[i].end <= offset || tag.startsWith("<!")) continue;
      String? quote;
      for (var j = 0; j < offset - tokens[i].start; j++) {
        if (quote == null) {
          if (tag[j] == '"' || tag[j] == "'") quote = tag[j];
        } else if (tag[j] == quote) {
          quote = null;
        }
      }
      return quote != null;
    }
    return false;
  }

  for (final line in text.split("\n")) {
    // What the line starts inside of: a tag or comment opened on a line above.
    while (next < tokens.length && tokens[next].end <= at) {
      depth = _after(depth, tokens[next++][0]!);
    }
    final inside = next < tokens.length && tokens[next].start < at
        ? tokens[next][0]!
        : null;
    // A value that goes on past the line keeps the blanks at its end.
    final open = quoted(at + line.length);
    final trimmed = open ? line.trimLeft() : line.trim();
    if (quoted(at)) {
      lines.add(open ? line : line.trimRight());
    } else if (inside != null && inside.startsWith("<!")) {
      lines.add(line.trimRight());
    } else if (trimmed.isEmpty) {
      if (lines.isNotEmpty && lines.last.isNotEmpty) lines.add("");
    } else {
      final level = inside != null
          ? depth + 1
          : depth - (trimmed.startsWith("</") ? 1 : 0);
      lines.add("${"  " * (level < 0 ? 0 : level)}$trimmed");
    }
    at += line.length + 1;
  }
  while (lines.isNotEmpty && lines.last.isEmpty) {
    lines.removeLast();
  }
  return lines.isEmpty ? "" : "${lines.join("\n")}\n";
}

// Comments, CDATA, declarations and tags, whose quoted values may hold `>`.
final RegExp _markup = RegExp(
  r"""<!--[\s\S]*?(?:-->|$)|<!\[CDATA\[[\s\S]*?(?:\]\]>|$)|<(?:"[^"]*"|'[^']*'|[^<>"'])*>""",
);

// The depth of what follows a piece of markup.
int _after(int depth, String markup) {
  if (markup.startsWith("</")) return depth > 0 ? depth - 1 : 0;
  if (markup.startsWith("<!") ||
      markup.startsWith("<?") ||
      markup.endsWith("/>")) {
    return depth;
  }
  return depth + 1;
}
