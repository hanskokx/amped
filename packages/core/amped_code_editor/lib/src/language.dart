import "package:amped_maki/amped_maki_core.dart";
import "package:amped_preset/amped_preset.dart";

import "xml_tokens.dart";

/// A stretch of code that is colored: [kind] names its color in the studios'
/// syntax colors.
class CodeSpan {
  const CodeSpan(this.start, this.end, this.kind);

  final int start;
  final int end;
  final String kind;
}

/// How a language writes a comment: to the end of a line, between two marks,
/// both or neither.
class CodeComments {
  const CodeComments({this.line, this.open, this.close});

  final String? line;
  final String? open;
  final String? close;
}

/// What the editor knows of the language of its text.
class CodeLanguage {
  const CodeLanguage({required this.highlight, required this.comments});

  /// The colored stretches of a text, in order and apart.
  final List<CodeSpan> Function(String source) highlight;

  final CodeComments comments;

  static const CodeLanguage plain = CodeLanguage(
    highlight: _none,
    comments: CodeComments(),
  );

  static const CodeLanguage maki = CodeLanguage(
    highlight: _maki,
    comments: CodeComments(line: "//", open: "/*", close: "*/"),
  );

  static const CodeLanguage xml = CodeLanguage(
    highlight: _xml,
    comments: CodeComments(open: "<!--", close: "-->"),
  );

  static const CodeLanguage preset = CodeLanguage(
    highlight: _preset,
    comments: CodeComments(line: "//"),
  );

  /// A file of settings: `[sections]` of `key=value` lines.
  static const CodeLanguage ini = CodeLanguage(
    highlight: _ini,
    comments: CodeComments(line: ";"),
  );

  /// A classic skin's `viscolor.txt`: a color of `r,g,b` on each line.
  static const CodeLanguage visColors = CodeLanguage(
    highlight: _visColors,
    comments: CodeComments(line: "//"),
  );
}

List<CodeSpan> _none(String source) => const [];

// Each line of a text, with the offset it starts at.
Iterable<(int, String)> _lines(String source) sync* {
  var at = 0;
  for (final line in source.split("\n")) {
    yield (at, line);
    at += line.length + 1;
  }
}

List<CodeSpan> _ini(String source) {
  final spans = <CodeSpan>[];
  for (final (at, line) in _lines(source)) {
    // The stretch of the line from [start] to [end], without its blanks.
    void add(int start, int end, String kind) {
      final part = line.substring(start, end);
      final from = start + part.length - part.trimLeft().length;
      final to = start + part.trimRight().length;
      if (from < to) spans.add(CodeSpan(at + from, at + to, kind));
    }

    final trimmed = line.trim();
    if (trimmed.startsWith(";") || trimmed.startsWith("#")) {
      add(0, line.length, "comment");
    } else if (trimmed.startsWith("[")) {
      add(0, line.length, "header");
    } else {
      final equals = line.indexOf("=");
      if (equals < 0) continue;
      add(0, equals, "property");
      add(equals, equals + 1, "operator");
      final value = line.substring(equals + 1).trim();
      add(
        equals + 1,
        line.length,
        _hexColor.hasMatch(value) ? "color" : "value",
      );
    }
  }
  return spans;
}

final RegExp _hexColor = RegExp(r"^#?[0-9a-fA-F]{6}$");
final RegExp _visPart = RegExp(r"\d+|,");

List<CodeSpan> _visColors(String source) {
  final spans = <CodeSpan>[];
  for (final (at, line) in _lines(source)) {
    final comment = line.indexOf("//");
    final code = comment < 0 ? line : line.substring(0, comment);
    for (final match in _visPart.allMatches(code)) {
      spans.add(
        CodeSpan(
          at + match.start,
          at + match.end,
          match[0] == "," ? "operator" : "number",
        ),
      );
    }
    if (comment >= 0) {
      spans.add(
        CodeSpan(at + comment, at + line.trimRight().length, "comment"),
      );
    }
  }
  return spans;
}

List<CodeSpan> _preset(String source) => [
  for (final span in highlightPreset(source))
    CodeSpan(span.start, span.end, span.kind.name),
];

List<CodeSpan> _maki(String source) => _spans(tokenizeMaki(source));

List<CodeSpan> _xml(String source) => _spans(tokenizeXml(source));

List<CodeSpan> _spans(List<MakiToken> tokens) => [
  for (final token in tokens)
    if (makiSyntaxKind(token.kind) case final kind?)
      CodeSpan(token.start, token.end, kind),
];

/// The syntax color a script's [kind] of token takes, or null for one shown
/// as plain text.
String? makiSyntaxKind(MakiTokenKind kind) => switch (kind) {
  MakiTokenKind.keyword => "keyword",
  MakiTokenKind.type => "property",
  MakiTokenKind.className => "function",
  MakiTokenKind.number => "number",
  MakiTokenKind.string => "string",
  MakiTokenKind.comment => "comment",
  MakiTokenKind.preprocessor => "header",
  MakiTokenKind.identifier || MakiTokenKind.operator => null,
};
