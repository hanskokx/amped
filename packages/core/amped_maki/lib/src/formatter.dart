import "tokenizer.dart";

const String _indent = "  ";

const Set<String> _binary = {
  "+",
  "-",
  "*",
  "/",
  "%",
  "&",
  "|",
  "^",
  "<<",
  ">>",
  "<",
  ">",
  "<=",
  ">=",
  "==",
  "!=",
  "&&",
  "||",
  "=",
  "+=",
  "-=",
  "*=",
  "/=",
  ":",
};

/// Sets out [source] the way the studio's editor does: two spaces of
/// indentation per brace (and two more inside an open parenthesis), one space
/// around binary operators and after commas and the keywords `if`, `while`
/// and `for`, none inside parentheses, before `;`, `,` or around `.`, at most
/// one blank line in a row, no trailing space, and a final newline.
///
/// Only whitespace changes (and line ends become `\n`): the tokens, their
/// order and the line each one is on stay as they are, so the compiled script
/// is the same. Text inside strings and comments is untouched, a block
/// comment's later lines are kept as they are, and a preprocessor line keeps
/// its text. Formatting what is already formatted changes nothing.
String formatMaki(String source) {
  final text = source.replaceAll("\r\n", "\n").replaceAll("\r", "\n");
  final tokens = tokenizeMaki(text);
  final lines = text.split("\n");
  // The offset each line starts at.
  final starts = <int>[];
  var offset = 0;
  for (final line in lines) {
    starts.add(offset);
    offset += line.length + 1;
  }
  // The tokens by the line they start on.
  final byLine = List.generate(lines.length, (_) => <MakiToken>[]);
  var line = 0;
  for (final token in tokens) {
    while (line + 1 < starts.length && starts[line + 1] <= token.start) {
      line++;
    }
    byLine[line].add(token);
  }
  // Whether each line starts inside a comment that began on an earlier one.
  final continued = List.filled(lines.length, false);
  for (final token in tokens) {
    if (token.kind != MakiTokenKind.comment) continue;
    final first = byLine.indexWhere((l) => l.contains(token));
    for (var i = first + 1; i < lines.length && starts[i] < token.end; i++) {
      continued[i] = true;
    }
  }

  final out = <String>[];
  var depth = 0;
  var parens = 0;
  var blank = false;
  for (var i = 0; i < lines.length; i++) {
    if (continued[i]) {
      out.add(lines[i].trimRight());
      blank = false;
      // A comment's end can be followed by code; its braces still count.
      for (final token in byLine[i]) {
        _count(token, text, (d) => depth += d, (p) => parens += p);
      }
      continue;
    }
    final row = byLine[i];
    if (row.isEmpty) {
      if (!blank && out.isNotEmpty) out.add("");
      blank = true;
      continue;
    }
    blank = false;
    final first = row.first;
    final firstText = first.text(text);
    var level = depth;
    if (first.kind == MakiTokenKind.operator && firstText == "}") level--;
    if (level < 0) level = 0;
    var indent = first.kind == MakiTokenKind.preprocessor
        ? ""
        : _indent * level;
    if (parens > 0 &&
        first.kind != MakiTokenKind.preprocessor &&
        !(first.kind == MakiTokenKind.operator && firstText == ")")) {
      indent += _indent;
    }
    out.add("$indent${_spaced(row, text)}");
    for (final token in row) {
      _count(token, text, (d) => depth += d, (p) => parens += p);
    }
    if (depth < 0) depth = 0;
    if (parens < 0) parens = 0;
  }
  while (out.isNotEmpty && out.last.isEmpty) {
    out.removeLast();
  }
  return out.isEmpty ? "" : "${out.join("\n")}\n";
}

void _count(
  MakiToken token,
  String text,
  void Function(int) braces,
  void Function(int) parens,
) {
  if (token.kind != MakiTokenKind.operator) return;
  switch (token.text(text)) {
    case "{":
      braces(1);
    case "}":
      braces(-1);
    case "(":
      parens(1);
    case ")":
      parens(-1);
  }
}

bool _isOperand(MakiToken token, String text) {
  switch (token.kind) {
    case MakiTokenKind.identifier ||
        MakiTokenKind.className ||
        MakiTokenKind.number ||
        MakiTokenKind.string:
      return true;
    case MakiTokenKind.keyword:
      return const {"true", "false", "null"}.contains(
        token.text(text).toLowerCase(),
      );
    case MakiTokenKind.operator:
      return const {")", "]"}.contains(token.text(text));
    default:
      return false;
  }
}

/// How an operator token is used, which decides its spacing.
enum _Role { word, unary, prefixStep, postfixStep, binary }

/// One source line's tokens joined with the spacing the rules ask for.
String _spaced(List<MakiToken> row, String text) {
  final out = StringBuffer();
  MakiToken? previous;
  var previousRole = _Role.word;
  for (final token in row) {
    final value = token.text(text);
    final role = _roleOf(token, value, previous, previousRole, text);
    if (previous != null &&
        _space(
          previous,
          previous.text(text),
          previousRole,
          token,
          value,
          role,
          text,
        )) {
      out.write(" ");
    }
    out.write(value);
    previous = token;
    previousRole = role;
  }
  return out.toString();
}

_Role _roleOf(
  MakiToken token,
  String value,
  MakiToken? previous,
  _Role previousRole,
  String text,
) {
  if (token.kind != MakiTokenKind.operator) return _Role.word;
  // An operator after something that ends an operand has an operand on its
  // left; after anything else it applies to what follows.
  final operandBefore =
      previous != null &&
      previousRole != _Role.unary &&
      previousRole != _Role.prefixStep &&
      (previousRole == _Role.postfixStep || _isOperand(previous, text));
  switch (value) {
    case "!" || "~":
      return _Role.unary;
    case "-" || "+":
      return operandBefore ? _Role.binary : _Role.unary;
    case "++" || "--":
      return operandBefore ? _Role.postfixStep : _Role.prefixStep;
    default:
      return _binary.contains(value) ? _Role.binary : _Role.word;
  }
}

bool _space(
  MakiToken previous,
  String before,
  _Role previousRole,
  MakiToken token,
  String value,
  _Role role,
  String text,
) {
  if (previousRole == _Role.unary || previousRole == _Role.prefixStep) {
    return false;
  }
  final isOp = token.kind == MakiTokenKind.operator;
  final wasOp = previous.kind == MakiTokenKind.operator;
  if (isOp) {
    if (role == _Role.postfixStep) return false;
    if (const {";", ",", ")", "]", "."}.contains(value)) return false;
  }
  if (wasOp && const {"(", "[", "."}.contains(before)) return false;
  if (isOp && value == "(") {
    if (previous.kind == MakiTokenKind.keyword) {
      return !const {"true", "false", "null"}.contains(before.toLowerCase());
    }
    if (wasOp) {
      return !const {")", "]"}.contains(before) &&
          previousRole != _Role.postfixStep;
    }
    return previous.kind == MakiTokenKind.comment ||
        previous.kind == MakiTokenKind.preprocessor;
  }
  if (isOp && value == "[") {
    return !_isOperand(previous, text) && previousRole != _Role.postfixStep;
  }
  return true;
}
