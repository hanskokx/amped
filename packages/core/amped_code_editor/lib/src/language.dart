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
}

List<CodeSpan> _none(String source) => const [];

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
