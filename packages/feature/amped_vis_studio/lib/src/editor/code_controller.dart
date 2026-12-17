import "dart:math";

import "package:amped_preset/amped_preset.dart";
import "package:flutter/widgets.dart";

import "../theme/colors.dart";

const String _indent = "  ";

/// A preset's text, colored by what each part of it is, with the place of an
/// error marked.
class PresetCodeController extends TextEditingController {
  PresetCodeController({super.text});

  /// The line and column to mark as wrong, both from 1.
  (int, int)? get errorPlace => _errorPlace;
  (int, int)? _errorPlace;

  set errorPlace((int, int)? place) {
    if (place == _errorPlace) return;
    _errorPlace = place;
    notifyListeners();
  }

  /// The line with the error, from 1.
  int? get errorLine => _errorPlace?.$1;

  /// The text the colors were last worked out for.
  String? _colored;
  List<PresetSpan> _highlight = const [];

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final source = text;
    if (_colored != source) {
      _colored = source;
      _highlight = highlightPreset(source);
    }
    final mark = _markOffset(source);
    const wrong = TextStyle(
      backgroundColor: AmpedColors.errorMark,
      decoration: TextDecoration.underline,
      decorationColor: AmpedColors.bad,
      decorationThickness: 2,
    );
    final children = <TextSpan>[];
    var at = 0;
    // The text up to [end] in [color], with the place of the error marked.
    void add(int end, Color? color) {
      while (at < end) {
        final marked = at == mark;
        var stop = end;
        if (marked) {
          stop = min(stop, at + 1);
        } else if (mark > at) {
          stop = min(stop, mark);
        }
        final plain = color == null ? null : TextStyle(color: color);
        children.add(
          TextSpan(
            text: source.substring(at, stop),
            style: marked ? wrong.merge(plain) : plain,
          ),
        );
        at = stop;
      }
    }

    for (final span in _highlight) {
      add(span.start, null);
      add(span.end, AmpedColors.syntax[span.kind.name]);
    }
    add(source.length, null);
    return TextSpan(style: style, children: children);
  }

  /// Where the error's one marked character is, or -1. On a line-wide
  /// error, it is where the line's text starts.
  int _markOffset(String source) {
    final place = _errorPlace;
    if (place == null) return -1;
    final lines = source.split("\n");
    final index = (place.$1 - 1).clamp(0, lines.length - 1);
    final line = lines[index];
    var column = place.$2 - 1;
    if (column <= 0) column = line.length - line.trimLeft().length;
    if (column >= line.length) return -1;
    return offsetOf(source, place.$1, 1) + column;
  }

  /// Where [line] and [column], both from 1, are in [source].
  static int offsetOf(String source, int line, int column) {
    final lines = source.split("\n");
    final index = (line - 1).clamp(0, lines.length - 1);
    var offset = 0;
    for (var i = 0; i < index; i++) {
      offset += lines[i].length + 1;
    }
    return offset + (column - 1).clamp(0, lines[index].length);
  }

  /// The line the caret is on, from 1.
  int get caretLine {
    final at = selection.isValid ? selection.start : 0;
    return "\n".allMatches(text.substring(0, min(at, text.length))).length + 1;
  }

  /// [value] with what Enter types: a new line indented as the one before,
  /// and further after what opens a block.
  static TextEditingValue newLine(TextEditingValue value) {
    final selection = value.selection;
    final before = value.text.substring(0, selection.start);
    final line = before.substring(before.lastIndexOf("\n") + 1);
    var space = RegExp(r"^[ \t]*").firstMatch(line)![0]!;
    final trimmed = line.trim();
    final comment = presetCommentStart(trimmed);
    final code = comment < 0 ? trimmed : trimmed.substring(0, comment).trim();
    if (code.startsWith("repeat ") ||
        "(".allMatches(code).length > ")".allMatches(code).length) {
      space += _indent;
    }
    return _typed(value, "\n$space");
  }

  /// [value] with what Tab does: it indents, or with [back] takes an indent
  /// away. A selection over several lines moves them all.
  static TextEditingValue tab(TextEditingValue value, {bool back = false}) {
    final text = value.text;
    final start = value.selection.start, end = value.selection.end;
    final several = text.substring(start, end).contains("\n");
    if (!back && !several) return _typed(value, _indent);
    final from = start == 0 ? 0 : text.lastIndexOf("\n", start - 1) + 1;
    var to = text.indexOf(
      "\n",
      end > start && text[end - 1] == "\n" ? end - 1 : end,
    );
    if (to < 0) to = text.length;
    final lines = text.substring(from, to).split("\n");
    final shifted = [
      for (final line in lines)
        back
            ? line.replaceFirst(RegExp("^( {1,${_indent.length}}|\t)"), "")
            : (line.isEmpty ? line : "$_indent$line"),
    ];
    final result = shifted.join("\n");
    if (result == text.substring(from, to)) return value;
    final caret = (start + shifted.first.length - lines.first.length).clamp(
      from,
      from + result.length,
    );
    return TextEditingValue(
      text: text.replaceRange(from, to, result),
      selection: several
          ? TextSelection(baseOffset: from, extentOffset: from + result.length)
          : TextSelection.collapsed(offset: caret),
    );
  }

  static TextEditingValue _typed(TextEditingValue value, String typed) {
    final selection = value.selection;
    return TextEditingValue(
      text: value.text.replaceRange(selection.start, selection.end, typed),
      selection: TextSelection.collapsed(
        offset: selection.start + typed.length,
      ),
    );
  }
}
