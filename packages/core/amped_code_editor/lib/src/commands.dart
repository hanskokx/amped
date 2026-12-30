import "package:amped_highlight/amped_highlight.dart";
import "package:flutter/services.dart";

/// One step of indentation.
const String indentStep = "  ";

final RegExp _space = RegExp(r"^[ \t]*");
final RegExp _word = RegExp("[A-Za-z_0-9]");

/// The lines the selection touches, as offsets of their start and end.
(int, int) selectedLines(String text, TextSelection selection) {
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
  final (start, end) = selectedLines(value.text, value.selection);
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

/// Comments the selected lines out, or back in: with the language's line
/// comment, or with one that only has a pair of marks, around them.
TextEditingValue toggleComment(
  TextEditingValue value, [
  CodeComments comments = const CodeComments(line: "//"),
]) {
  final mark = comments.line;
  if (mark == null) return _toggleAround(value, comments);
  return _change(value, (lines) {
    final full = lines.where((l) => l.trim().isNotEmpty);
    if (full.isEmpty) return lines;
    if (full.every((l) => l.trimLeft().startsWith(mark))) {
      final gone = RegExp("${RegExp.escape(mark)} ?");
      return [for (final l in lines) l.replaceFirst(gone, "")];
    }
    final depth = full
        .map((l) => _space.firstMatch(l)![0]!.length)
        .reduce((a, b) => a < b ? a : b);
    return [
      for (final l in lines)
        l.trim().isEmpty
            ? l
            : "${l.substring(0, depth)}$mark ${l.substring(depth)}",
    ];
  });
}

// The selected lines put between the language's marks, or taken out of them.
TextEditingValue _toggleAround(TextEditingValue value, CodeComments comments) {
  final (open, close) = (comments.open, comments.close);
  if (open == null || close == null) return value;
  return _change(value, (lines) {
    final block = lines.join("\n");
    final lead = _space.firstMatch(block)![0]!;
    final body = block.substring(lead.length);
    if (body.startsWith(open) && body.trimRight().endsWith(close)) {
      final inner = body.trimRight();
      return [
        lead +
            inner
                .substring(open.length, inner.length - close.length)
                .replaceFirst(RegExp("^ "), "")
                .replaceFirst(RegExp(r" $"), ""),
      ];
    }
    return ["$lead$open $body $close"];
  });
}

/// Puts the selection between the language's marks, or takes it out of them.
TextEditingValue toggleBlockComment(
  TextEditingValue value,
  CodeComments comments,
) {
  final (open, close) = (comments.open, comments.close);
  final selection = value.selection;
  if (open == null || close == null || !selection.isValid) return value;
  if (selection.isCollapsed) return _toggleAround(value, comments);
  final picked = selection.textInside(value.text);
  final commented = picked.startsWith(open) && picked.endsWith(close);
  final next = commented
      ? picked.substring(open.length, picked.length - close.length).trim()
      : "$open $picked $close";
  return TextEditingValue(
    text: value.text.replaceRange(selection.start, selection.end, next),
    selection: TextSelection(
      baseOffset: selection.start,
      extentOffset: selection.start + next.length,
    ),
  );
}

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
  return indentLines(value);
}

/// Indents every line the selection touches.
TextEditingValue indentLines(TextEditingValue value) => _change(
  value,
  // An empty line among others stays empty; one on its own is indented.
  (lines) => [
    for (final l in lines) l.isEmpty && lines.length > 1 ? l : "$indentStep$l",
  ],
);

/// Takes a step of indentation off the selected lines.
TextEditingValue outdent(TextEditingValue value) => _change(
  value,
  (lines) => [
    for (final l in lines) l.replaceFirst(RegExp("^(?: {1,2}|\t)"), ""),
  ],
);

/// Moves the selected lines one up, or with [down] one down.
TextEditingValue moveLines(TextEditingValue value, {required bool down}) {
  if (!value.selection.isValid) return value;
  final (start, end) = selectedLines(value.text, value.selection);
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

/// Puts a copy of the selected lines below them and stands on the copy, or
/// with [up] stays on the upper one.
TextEditingValue duplicateLines(TextEditingValue value, {bool up = false}) {
  if (!value.selection.isValid) return value;
  final (start, end) = selectedLines(value.text, value.selection);
  final copy = "\n${value.text.substring(start, end)}";
  final by = up ? 0 : copy.length;
  return TextEditingValue(
    text: value.text.replaceRange(end, end, copy),
    selection: value.selection.copyWith(
      baseOffset: value.selection.baseOffset + by,
      extentOffset: value.selection.extentOffset + by,
    ),
  );
}

/// Takes the selected lines out.
TextEditingValue deleteLines(TextEditingValue value) {
  if (!value.selection.isValid) return value;
  var (start, end) = selectedLines(value.text, value.selection);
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

/// Selects the whole of the lines the selection touches, with the break that
/// ends them; again, the next line too.
TextEditingValue selectLine(TextEditingValue value) {
  if (!value.selection.isValid) return value;
  final selection = value.selection;
  final (start, _) = selectedLines(value.text, selection);
  final end = value.text.indexOf("\n", selection.end);
  return value.copyWith(
    selection: TextSelection(
      baseOffset: start,
      extentOffset: end < 0 ? value.text.length : end + 1,
    ),
  );
}

/// Opens an empty line below the selected ones, or with [above] above them,
/// indented as the line it is opened beside.
TextEditingValue insertLine(TextEditingValue value, {bool above = false}) {
  if (!value.selection.isValid) return value;
  final (start, end) = selectedLines(value.text, value.selection);
  final lead = _space.firstMatch(value.text.substring(start, end))![0]!;
  final at = above ? start : end;
  return TextEditingValue(
    text: value.text.replaceRange(at, at, above ? "$lead\n" : "\n$lead"),
    selection: TextSelection.collapsed(
      offset: at + lead.length + (above ? 0 : 1),
    ),
  );
}

/// The word at [offset], or a collapsed selection there when there is none.
TextSelection wordAt(String text, int offset) {
  var start = offset, end = offset;
  while (start > 0 && _word.hasMatch(text[start - 1])) {
    start--;
  }
  while (end < text.length && _word.hasMatch(text[end])) {
    end++;
  }
  return TextSelection(baseOffset: start, extentOffset: end);
}

/// Picks the word at the caret; with something picked already, the next place
/// it says the same, going round to the top.
TextEditingValue selectNext(TextEditingValue value) {
  final selection = value.selection;
  if (!selection.isValid) return value;
  final text = value.text;
  if (selection.isCollapsed) {
    final word = wordAt(text, selection.start);
    return word.isCollapsed ? value : value.copyWith(selection: word);
  }
  final picked = selection.textInside(text);
  var at = text.indexOf(picked, selection.end);
  if (at < 0) at = text.indexOf(picked);
  return value.copyWith(
    selection: TextSelection(baseOffset: at, extentOffset: at + picked.length),
  );
}
