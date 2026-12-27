/// Sets out a skin's XML: two spaces of indentation for each element a line is
/// inside, and two more for the later lines of a tag.
///
/// Only the indentation, trailing space, runs of blank lines (at most one is
/// kept) and line ends (they become `\n`) change. Lines stay where they are,
/// and the later lines of a comment are kept as they are.
String formatXml(String source) {
  final text = source.replaceAll("\r\n", "\n").replaceAll("\r", "\n");
  final tokens = _markup.allMatches(text).toList();
  final lines = <String>[];
  var depth = 0;
  var at = 0;
  var next = 0;
  for (final line in text.split("\n")) {
    // What the line starts inside of: a tag or comment opened on a line above.
    while (next < tokens.length && tokens[next].end <= at) {
      depth = _after(depth, tokens[next++][0]!);
    }
    final inside = next < tokens.length && tokens[next].start < at
        ? tokens[next][0]!
        : null;
    final trimmed = line.trim();
    if (inside != null && inside.startsWith("<!")) {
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
