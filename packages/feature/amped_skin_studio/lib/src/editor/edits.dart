import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_maki/amped_maki_core.dart";
import "package:flutter/services.dart";

export "package:amped_code_editor/amped_code_editor.dart"
    show
        deleteLines,
        duplicateLines,
        indent,
        indentStep,
        moveLines,
        outdent,
        selectNext,
        toggleComment;

const Map<String, String> _pairs = {"(": ")", "[": "]", "{": "}"};
const String _quote = '"';

final RegExp _space = RegExp(r"^[ \t]*");

/// What typing does in a script: a bracket or a quote brings its partner,
/// typing a partner that is there steps over it, deleting the first of an
/// empty pair takes both, and a new line keeps the indentation.
class MakiTyping extends TextInputFormatter {
  MakiTyping({this.pairs = true});

  /// Whether brackets and quotes are paired; off for text that is no script.
  final bool pairs;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final caret = newValue.selection.baseOffset;
    if (!newValue.selection.isCollapsed || caret < 0) return newValue;
    final text = newValue.text;
    final grown = text.length - oldValue.text.length;
    final before = oldValue.selection;
    if (grown == 1 && before.isCollapsed && caret > 0) {
      final typed = text[caret - 1];
      if (typed == "\n") return _newLine(newValue);
      if (!pairs) return newValue;
      final next = caret < text.length ? text[caret] : "";
      // Over the partner already there.
      if ((_pairs.containsValue(typed) || typed == _quote) && next == typed) {
        return TextEditingValue(
          text: oldValue.text,
          selection: TextSelection.collapsed(offset: caret),
        );
      }
      final partner = typed == _quote ? _quote : _pairs[typed];
      final free = next.isEmpty || " \t\n)]};,".contains(next);
      if (partner == null || !free || _quoted(oldValue.text, caret - 1)) {
        return newValue;
      }
      return newValue.copyWith(
        text: text.substring(0, caret) + partner + text.substring(caret),
      );
    }
    if (pairs && grown == -1 && before.isCollapsed) {
      final at = before.baseOffset;
      if (at != caret + 1 || caret >= text.length) return newValue;
      final gone = oldValue.text[caret];
      final partner = gone == _quote ? _quote : _pairs[gone];
      if (partner != text[caret]) return newValue;
      return newValue.copyWith(
        text: text.substring(0, caret) + text.substring(caret + 1),
      );
    }
    return newValue;
  }

  // Whether the place is inside a string or a comment.
  bool _quoted(String text, int offset) => tokenizeMaki(text).any(
    (t) =>
        (t.kind == MakiTokenKind.comment || t.kind == MakiTokenKind.string) &&
        t.start < offset &&
        offset < t.end,
  );

  TextEditingValue _newLine(TextEditingValue value) {
    final caret = value.selection.baseOffset;
    final text = value.text;
    final before = text.substring(0, caret - 1);
    final line = before.substring(before.lastIndexOf("\n") + 1);
    final lead = _space.firstMatch(line)![0]!;
    final opens = line.trimRight().endsWith("{");
    final added = opens ? "$lead$indentStep" : lead;
    // Between a pair of braces the closing one goes to a line of its own.
    final after = opens && caret < text.length && text[caret] == "}"
        ? "\n$lead"
        : "";
    return TextEditingValue(
      text: text.substring(0, caret) + added + after + text.substring(caret),
      selection: TextSelection.collapsed(offset: caret + added.length),
    );
  }
}

/// The offsets of the bracket beside [caret] and of its partner, or null.
/// Brackets in strings and comments do not count.
(int, int)? matchingBrackets(String text, List<MakiToken> tokens, int caret) {
  final brackets = <int>[
    for (final t in tokens)
      if (t.kind == MakiTokenKind.operator)
        for (var i = t.start; i < t.end; i++)
          if ("()[]{}".contains(text[i])) i,
  ];
  var index = brackets.indexOf(caret - 1);
  if (index < 0) index = brackets.indexOf(caret);
  if (index < 0) return null;
  final at = brackets[index];
  final bracket = text[at];
  final forward = _pairs.containsKey(bracket);
  final partner = forward
      ? _pairs[bracket]!
      : _pairs.entries.firstWhere((e) => e.value == bracket).key;
  final step = forward ? 1 : -1;
  var depth = 0;
  for (var i = index; i >= 0 && i < brackets.length; i += step) {
    final here = text[brackets[i]];
    if (here == bracket) depth++;
    if (here == partner) depth--;
    if (depth == 0) return (at, brackets[i]);
  }
  return null;
}

/// Where [query] is in [text], left to right without overlaps.
List<TextRange> findAll(String text, String query, {bool matchCase = false}) {
  if (query.isEmpty) return const [];
  final pattern = RegExp(RegExp.escape(query), caseSensitive: matchCase);
  return [
    for (final m in pattern.allMatches(text))
      TextRange(start: m.start, end: m.end),
  ];
}
