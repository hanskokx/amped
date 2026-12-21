import "maki_classes.g.dart";

/// What a stretch of a script is, for coloring it.
enum MakiTokenKind {
  /// `if`, `while`, `function`, `global`, `new`, `true`...
  keyword,

  /// `int`, `string`, `boolean`, `float`, `double`, `any`, `void`.
  type,

  /// The name of a class of the language: `Button`, `Timer`, `System`.
  className,

  /// Any other name.
  identifier,

  /// An integer, hex or float literal.
  number,

  /// A string literal, with its quotes. One that is not closed runs to the
  /// end of its line.
  string,

  /// A `//` or `/* */` comment, with its delimiters.
  comment,

  /// A preprocessor line: `#include`, `#define`... up to a trailing comment.
  preprocessor,

  /// An operator or a bracket, a `;`, `,` or `.`.
  operator,
}

/// A stretch of source text: where it starts (a UTF-16 offset), how long it
/// is and what it is.
class MakiToken {
  const MakiToken(this.kind, this.start, this.length);

  final MakiTokenKind kind;
  final int start;
  final int length;

  int get end => start + length;

  String text(String source) => source.substring(start, end);

  @override
  String toString() => "$kind[$start,$end)";

  @override
  bool operator ==(Object other) =>
      other is MakiToken &&
      other.kind == kind &&
      other.start == start &&
      other.length == length;

  @override
  int get hashCode => Object.hash(kind, start, length);
}

const Set<String> _keywords = {
  "break",
  "class",
  "complete",
  "continue",
  "define",
  "delete",
  "else",
  "extern",
  "false",
  "for",
  "function",
  "global",
  "if",
  "member",
  "new",
  "null",
  "return",
  "static",
  "true",
  "while",
};

const Set<String> _types = {
  "any",
  "bool",
  "boolean",
  "double",
  "float",
  "int",
  "string",
  "void",
};

final RegExp _number = RegExp(
  r"0[xX][0-9a-fA-F]+|\d+\.\d*(?:[eE][+-]?\d+)?|\.\d+|\d+",
);
final RegExp _word = RegExp(r"[A-Za-z_][A-Za-z_0-9]*");
final RegExp _operator = RegExp(
  r"<<|>>|<=|>=|==|!=|&&|\|\||\+\+|--|\+=|-=|\*=|/=|[-+*/%&|^~!<>=(){};,.:\[\]]",
);

/// Splits [source] into the tokens a highlighter colors, without whitespace.
///
/// It never fails and does not need a script to be correct: text it cannot
/// place is a one-character operator, so an editor can color a script as it
/// is being typed. A block comment that is not closed runs to the end of the
/// text. Class names come from the language's class table.
List<MakiToken> tokenizeMaki(String source) {
  final tokens = <MakiToken>[];
  var i = 0;
  // Whether only whitespace has been seen on this line, so a `#` starts a
  // preprocessor directive.
  var lineStart = true;
  while (i < source.length) {
    final c = source[i];
    if (c == "\n") {
      lineStart = true;
      i++;
      continue;
    }
    if (c == " " || c == "\t" || c == "\r" || c == "\f") {
      i++;
      continue;
    }
    if (c == "/" && source.startsWith("//", i)) {
      final end = _lineEnd(source, i);
      tokens.add(MakiToken(MakiTokenKind.comment, i, end - i));
      i = end;
      continue;
    }
    if (c == "/" && source.startsWith("/*", i)) {
      final close = source.indexOf("*/", i + 2);
      final end = close < 0 ? source.length : close + 2;
      tokens.add(MakiToken(MakiTokenKind.comment, i, end - i));
      // A comment that spans lines leaves the next line's start to the
      // newline inside it.
      lineStart = lineStart && !source.substring(i, end).contains("\n");
      i = end;
      continue;
    }
    if (c == "#" && lineStart) {
      // To the end of the line, or to a `//` that starts a comment (outside
      // an include's quotes).
      var end = i;
      var inString = false;
      while (end < source.length && source[end] != "\n") {
        if (source[end] == '"') inString = !inString;
        if (!inString && source.startsWith("//", end)) break;
        end++;
      }
      var trimmed = end;
      while (trimmed > i &&
          (source[trimmed - 1] == " " ||
              source[trimmed - 1] == "\t" ||
              source[trimmed - 1] == "\r")) {
        trimmed--;
      }
      tokens.add(MakiToken(MakiTokenKind.preprocessor, i, trimmed - i));
      i = end;
      lineStart = false;
      continue;
    }
    lineStart = false;
    if (c == '"') {
      var end = i + 1;
      while (end < source.length && source[end] != "\n") {
        if (source[end] == "\\" && end + 1 < source.length) {
          end += 2;
          continue;
        }
        if (source[end] == '"') {
          end++;
          break;
        }
        end++;
      }
      tokens.add(MakiToken(MakiTokenKind.string, i, end - i));
      i = end;
      continue;
    }
    final isDigit = c.codeUnitAt(0) >= 0x30 && c.codeUnitAt(0) <= 0x39;
    if (isDigit ||
        (c == "." && i + 1 < source.length && _isDigit(source, i + 1))) {
      final match = _number.matchAsPrefix(source, i)!;
      tokens.add(MakiToken(MakiTokenKind.number, i, match.end - i));
      i = match.end;
      continue;
    }
    final word = _word.matchAsPrefix(source, i);
    if (word != null) {
      final text = word[0]!.toLowerCase();
      final kind = _keywords.contains(text)
          ? MakiTokenKind.keyword
          : _types.contains(text)
          ? MakiTokenKind.type
          : makiClasses.containsKey(text)
          ? MakiTokenKind.className
          : MakiTokenKind.identifier;
      tokens.add(MakiToken(kind, i, word.end - i));
      i = word.end;
      continue;
    }
    final op = _operator.matchAsPrefix(source, i);
    final length = op == null ? 1 : op.end - i;
    tokens.add(MakiToken(MakiTokenKind.operator, i, length));
    i += length;
  }
  return tokens;
}

bool _isDigit(String source, int at) {
  final unit = source.codeUnitAt(at);
  return unit >= 0x30 && unit <= 0x39;
}

int _lineEnd(String source, int from) {
  final end = source.indexOf("\n", from);
  return end < 0 ? source.length : end;
}
