/// How a preset's text divides into lines of each kind, as the parser reads
/// them, for the tools that work on the text: the formatter, the highlighter
/// and an editor's check of whether a change matters.
library;

/// Where the `//` comment of [line] starts, or -1. A quoted string can't start
/// one.
int presetCommentStart(String line) {
  var quoted = false;
  for (var i = 0; i < line.length; i++) {
    if (line[i] == '"') quoted = !quoted;
    if (!quoted && line.startsWith("//", i)) return i;
  }
  return -1;
}

/// [line] without its comment.
String presetCode(String line) {
  final comment = presetCommentStart(line);
  return comment < 0 ? line : line.substring(0, comment);
}

/// An information line, `key: value`, whose value is read whole, so that it
/// can hold a web address.
final RegExp presetInformationLine = RegExp(r"^([a-z_]+)\s*:(.*)$");

/// A block's header, `[kind]` or `[shape name]`.
final RegExp presetHeaderLine = RegExp(r"^\[\s*([a-z]+)(?:\s+(\S+))?\s*\]$");

/// A block's property, `key: value`.
final RegExp presetPropertyLine = RegExp(r"^([a-z_]+)\s*:\s*(.*)$");
