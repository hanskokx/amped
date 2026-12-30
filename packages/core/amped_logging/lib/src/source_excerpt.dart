/// The lines of an exception's text that quote what could not be parsed. A
/// `FormatException` prints a piece of its source below its message, with a
/// caret under the character it stopped at: a stored login, a settings file or
/// a server's answer.
abstract final class SourceExcerpt {
  /// Replaces what was quoted.
  static const String placeholder = "<excerpt>";

  static final RegExp _line = RegExp(r"[^\r\n]+");

  /// Where the message of a `FormatException` ends, when it says where in the
  /// source it stopped. What follows on the line is the source.
  static final RegExp _position = RegExp(
    r"\(at (?:line \d+, )?(?:character|offset|position) \d+\)",
  );

  static final RegExp _header = RegExp(
    r"\bFormatException\b|" + _position.pattern,
  );

  static final RegExp _caret = RegExp(r"^\s*\^+\s*$");

  static final RegExp _closing = RegExp(r"""^[\s)\]}"'.,;]*$""");

  /// [text] without the source it quotes. A quote ends at its caret, or else
  /// at the next line that [isFrame] says is a stack frame.
  static String mask(String text, bool Function(String line) isFrame) {
    final List<String> lines = [
      for (final Match line in _line.allMatches(text)) line[0]!,
    ];
    int index = 0;
    bool quoting = false;
    return text.replaceAllMapped(_line, (match) {
      final String line = match[0]!;
      final int next = ++index;
      if (_caret.hasMatch(line)) {
        quoting = false;
        return line;
      }
      if (isFrame(line)) {
        quoting = false;
        return line;
      }
      if (quoting) return placeholder;
      if (_header.hasMatch(line)) {
        quoting = true;
        final Match? position = _position.firstMatch(line);
        if (position == null) return line;
        final String rest = line.substring(position.end);
        return _closing.hasMatch(rest)
            ? line
            : "${line.substring(0, position.end)} $placeholder";
      }
      final bool quoted = next < lines.length && _caret.hasMatch(lines[next]);
      return quoted ? placeholder : line;
    });
  }
}
