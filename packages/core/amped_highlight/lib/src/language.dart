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

List<CodeSpan> _xml(String source) => [
  for (final token in tokenizeXml(source))
    CodeSpan(token.start, token.end, switch (token.kind) {
      MakiTokenKind.keyword => "tag",
      MakiTokenKind.type => "attribute",
      MakiTokenKind.comment => "comment",
      _ => "string",
    }),
];

const Set<String> _control = {
  "break",
  "complete",
  "continue",
  "else",
  "for",
  "if",
  "return",
  "while",
};
const Set<String> _literals = {"true", "false", "null"};
const String _punctuation = "(){}[];,.";

final RegExp _constantName = RegExp(r"^[A-Z][A-Z0-9_]+$");
final RegExp _define = RegExp(
  r"^[ \t]*#[ \t]*define[ \t]+(\w+)",
  multiLine: true,
);

// The names of every member of the language's classes.
final Set<String> _members = {
  for (final klass in makiClasses.values) ...klass.members.keys,
};

/// A script's parts, with its names told apart by what stands around them and
/// by what the script declares.
List<CodeSpan> _maki(String source) {
  final tokens = tokenizeMaki(source);
  final code = [
    for (final token in tokens)
      if (token.kind != MakiTokenKind.comment) token,
  ];
  String textAt(int i) => i < 0 || i >= code.length ? "" : code[i].text(source);
  bool isName(int i) =>
      i >= 0 &&
      i < code.length &&
      (code[i].kind == MakiTokenKind.identifier ||
          code[i].kind == MakiTokenKind.className ||
          code[i].kind == MakiTokenKind.type);

  final defined = {for (final match in _define.allMatches(source)) match[1]!};
  final declared = <String>{};
  // The offsets of the names that are parameters, where declared and used.
  final parameters = <int>{};
  for (var i = 0; i + 1 < code.length; i++) {
    if (code[i].kind != MakiTokenKind.identifier || textAt(i + 1) != "(") {
      continue;
    }
    var close = i + 2;
    while (close < code.length && textAt(close) != ")") {
      close++;
    }
    // Only a declaration has a body.
    if (textAt(close + 1) != "{") continue;
    if (textAt(i - 1) != ".") declared.add(textAt(i).toLowerCase());
    final names = <String>{};
    for (var p = i + 2; p < close; p++) {
      if (code[p].kind == MakiTokenKind.identifier && isName(p - 1)) {
        names.add(textAt(p).toLowerCase());
        parameters.add(code[p].start);
      }
    }
    if (names.isEmpty) continue;
    var depth = 0;
    for (var t = close + 1; t < code.length; t++) {
      final text = textAt(t);
      if (text == "{") depth++;
      if (text == "}" && --depth == 0) break;
      if (textAt(t - 1) != "." && names.contains(text.toLowerCase())) {
        parameters.add(code[t].start);
      }
    }
  }

  final kinds = <int, String>{};
  for (var i = 0; i < code.length; i++) {
    final token = code[i];
    final text = textAt(i);
    final lower = text.toLowerCase();
    kinds[token.start] = switch (token.kind) {
      MakiTokenKind.keyword when _literals.contains(lower) => "constant",
      MakiTokenKind.keyword when _control.contains(lower) => "control",
      MakiTokenKind.keyword => "keyword",
      MakiTokenKind.type || MakiTokenKind.className => "type",
      MakiTokenKind.number => "number",
      MakiTokenKind.string => "string",
      MakiTokenKind.preprocessor => "header",
      MakiTokenKind.operator =>
        _punctuation.contains(text) ? "punctuation" : "operator",
      _ when parameters.contains(token.start) => "parameter",
      _ when textAt(i + 1) == "(" =>
        _members.contains(lower) && !declared.contains(lower)
            ? "builtin"
            : "function",
      _ when textAt(i - 1) == "." => "property",
      _ when defined.contains(text) || _constantName.hasMatch(text) =>
        "constant",
      _ => "variable",
    };
  }
  return [
    for (final token in tokens)
      CodeSpan(
        token.start,
        token.end,
        kinds[token.start] ?? _commentKind(token.text(source)),
      ),
  ];
}

String _commentKind(String text) =>
    text.startsWith("///") || (text.startsWith("/**") && text.length > 4)
    ? "docComment"
    : "comment";
