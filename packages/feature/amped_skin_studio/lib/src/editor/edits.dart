import "package:amped_maki/amped_maki_core.dart";
import "package:flutter/services.dart";

/// One step of indentation.
const String indentStep = "  ";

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

// The lines the selection touches, as offsets of their start and end.
(int, int) _lines(TextEditingValue value) {
  final text = value.text;
  final selection = value.selection;
  final start = selection.start == 0
      ? 0
      : text.lastIndexOf("\n", selection.start - 1) + 1;
  // A selection that ends at the start of a line leaves that line out.
  var last = selection.end;
  if (!selection.isCollapsed && text[last - 1] == "\n") last--;
  final end = text.indexOf("\n", last);
  return (start, end < 0 ? text.length : end);
}

// The value with the selected lines replaced by what [change] makes of them.
// A caret stays on its text; a selection covers the changed lines.
TextEditingValue _change(
  TextEditingValue value,
  List<String> Function(List<String> lines) change,
) {
  if (!value.selection.isValid) return value;
  final (start, end) = _lines(value);
  final old = value.text.substring(start, end);
  final changed = change(old.split("\n")).join("\n");
  final text = value.text.replaceRange(start, end, changed);
  final TextSelection selection;
  if (value.selection.isCollapsed) {
    final at = value.selection.baseOffset + changed.length - old.length;
    selection = TextSelection.collapsed(offset: at < start ? start : at);
  } else {
    selection = TextSelection(
      baseOffset: start,
      extentOffset: start + changed.length,
    );
  }
  return TextEditingValue(text: text, selection: selection);
}

/// Comments the selected lines out with `//`, or back in when every one of
/// them that says something is commented.
TextEditingValue toggleComment(TextEditingValue value) => _change(value, (
  lines,
) {
  final full = lines.where((l) => l.trim().isNotEmpty);
  if (full.isEmpty) return lines;
  if (full.every((l) => l.trimLeft().startsWith("//"))) {
    return [for (final l in lines) l.replaceFirst(RegExp("// ?"), "")];
  }
  final depth = full
      .map((l) => _space.firstMatch(l)![0]!.length)
      .reduce((a, b) => a < b ? a : b);
  return [
    for (final l in lines)
      l.trim().isEmpty ? l : "${l.substring(0, depth)}// ${l.substring(depth)}",
  ];
});

/// Indents the selected lines a step, or puts a step in at the caret.
TextEditingValue indent(TextEditingValue value) {
  final selection = value.selection;
  if (selection.isValid && selection.isCollapsed) {
    return TextEditingValue(
      text: value.text.replaceRange(
        selection.start,
        selection.end,
        indentStep,
      ),
      selection: TextSelection.collapsed(
        offset: selection.start + indentStep.length,
      ),
    );
  }
  return _change(
    value,
    (lines) => [for (final l in lines) l.isEmpty ? l : "$indentStep$l"],
  );
}

/// Takes a step of indentation off the selected lines.
TextEditingValue outdent(TextEditingValue value) => _change(
  value,
  (lines) => [
    for (final l in lines) l.replaceFirst(RegExp("^(?: {1,2}|\t)"), ""),
  ],
);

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

/// Moves the selected lines one up, or with [down] one down.
TextEditingValue moveLines(TextEditingValue value, {required bool down}) {
  if (!value.selection.isValid) return value;
  final (start, end) = _lines(value);
  final text = value.text;
  if (down ? end == text.length : start == 0) return value;
  final moved = text.substring(start, end);
  final int from, to, at;
  final String swapped;
  if (down) {
    final next = text.indexOf("\n", end + 1);
    to = next < 0 ? text.length : next;
    from = start;
    final other = text.substring(end + 1, to);
    swapped = "$other\n$moved";
    at = start + other.length + 1;
  } else {
    from = start < 2 ? 0 : text.lastIndexOf("\n", start - 2) + 1;
    to = end;
    swapped = "$moved\n${text.substring(from, start - 1)}";
    at = from;
  }
  final by = at - start;
  return TextEditingValue(
    text: text.replaceRange(from, to, swapped),
    selection: value.selection.copyWith(
      baseOffset: value.selection.baseOffset + by,
      extentOffset: value.selection.extentOffset + by,
    ),
  );
}

/// Puts a copy of the selected lines below them, and stands on the copy.
TextEditingValue duplicateLines(TextEditingValue value) {
  if (!value.selection.isValid) return value;
  final (start, end) = _lines(value);
  final copy = "\n${value.text.substring(start, end)}";
  return TextEditingValue(
    text: value.text.replaceRange(end, end, copy),
    selection: value.selection.copyWith(
      baseOffset: value.selection.baseOffset + copy.length,
      extentOffset: value.selection.extentOffset + copy.length,
    ),
  );
}

/// Takes the selected lines out.
TextEditingValue deleteLines(TextEditingValue value) {
  if (!value.selection.isValid) return value;
  var (start, end) = _lines(value);
  final text = value.text;
  if (end < text.length) {
    end++;
  } else if (start > 0) {
    start--;
  }
  final left = text.replaceRange(start, end, "");
  return TextEditingValue(
    text: left,
    selection: TextSelection.collapsed(offset: start.clamp(0, left.length)),
  );
}

final RegExp _word = RegExp("[A-Za-z_0-9]");

/// Picks the word at the caret; with something picked already, the next place
/// it says the same, going round to the top.
TextEditingValue selectNext(TextEditingValue value) {
  final selection = value.selection;
  if (!selection.isValid) return value;
  final text = value.text;
  if (selection.isCollapsed) {
    var start = selection.start, end = selection.start;
    while (start > 0 && _word.hasMatch(text[start - 1])) {
      start--;
    }
    while (end < text.length && _word.hasMatch(text[end])) {
      end++;
    }
    return start == end
        ? value
        : value.copyWith(
            selection: TextSelection(baseOffset: start, extentOffset: end),
          );
  }
  final picked = selection.textInside(text);
  var at = text.indexOf(picked, selection.end);
  if (at < 0) at = text.indexOf(picked);
  return value.copyWith(
    selection: TextSelection(baseOffset: at, extentOffset: at + picked.length),
  );
}
