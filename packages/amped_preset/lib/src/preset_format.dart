import "dart:convert";

import "preset.dart";
import "preset_expression.dart";
import "preset_source.dart";

/// [source] laid out the usual way: even spacing, `repeat` blocks and open
/// parentheses indented, one blank line before each block and never two
/// together. Comments are kept, and what the preset does is never changed.
///
/// Only a preset that loads can be formatted: for any other, this throws the
/// `PresetError` that says why.
String formatPreset(String source) {
  Preset.parse(source);
  final formatted = _Formatter().format(source);
  // A last guard, should the layout ever change what the engine reads, or
  // make a preset that was nearly too long into one that is.
  if (utf8.encode(formatted).length > Preset.maxBytes ||
      presetSignature(formatted) != presetSignature(source)) {
    return source;
  }
  return formatted;
}

/// What the engine reads of [source], which must have no characters outside
/// the language: two texts with the same signature make the same preset. It
/// leaves out comments, blank lines and spacing, so an editor can tell
/// whether a change needs the preset to start anew.
String presetSignature(String source) {
  final out = StringBuffer();
  _Formatter().format(source, signature: out);
  return out.toString();
}

class _Formatter {
  final List<String> _lines = [];

  /// Whether each of [_lines] is a comment and nothing else.
  final List<bool> _isComment = [];

  bool _inBlock = false;
  bool _inRepeat = false;

  /// The parentheses open at the end of the line before.
  int _open = 0;

  /// The last two tokens of the statement so far, which say how the next is
  /// spaced.
  PresetToken? _last;
  bool _lastWasPrefix = false;

  static final RegExp _spaces = RegExp(r"\s+");

  void _add(String line, {bool comment = false}) {
    _lines.add(line);
    _isComment.add(comment);
  }

  String format(String source, {StringBuffer? signature}) {
    var text = source;
    if (text.startsWith("﻿")) text = text.substring(1);
    final lines = text.split("\n");
    for (var index = 0; index < lines.length; index++) {
      final raw = lines[index].trimRight();
      final trimmed = raw.trim();
      if (trimmed.isEmpty) {
        if (_lines.isNotEmpty && _lines.last.isNotEmpty) _add("");
        continue;
      }
      if (trimmed.startsWith("//")) {
        _add("${_indent(_open)}$trimmed", comment: true);
        continue;
      }
      if (!_inBlock && index > 0) {
        final info = presetInformationLine.firstMatch(trimmed);
        if (info != null) {
          final value = info[2]!.trim();
          final line = value.isEmpty ? "${info[1]}:" : "${info[1]}: $value";
          _add(line);
          signature?.writeln(line);
          continue;
        }
      }

      final comment = presetCommentStart(raw);
      final code = presetCode(raw).trim();
      final String laidOut;
      if (index == 0) {
        laidOut = code.replaceAll(_spaces, " ");
        signature?.writeln(laidOut);
      } else if (_open == 0 && code.startsWith("[")) {
        laidOut = _header(code);
        _inBlock = true;
        _inRepeat = false;
        _separate();
        signature?.writeln(laidOut);
      } else if (!_inBlock) {
        laidOut = _outsideQuotes(code);
        signature?.writeln(laidOut);
      } else if (_open == 0 && presetPropertyLine.hasMatch(code)) {
        final property = presetPropertyLine.firstMatch(code)!;
        var value = property[2]!;
        if (property[1] == "keep") {
          value = [for (final name in value.split(",")) name.trim()].join(", ");
        }
        laidOut = "${property[1]}: $value";
        signature?.writeln(laidOut);
      } else {
        laidOut = _statement(code, index + 1, signature);
      }

      if (comment < 0) {
        _add(laidOut);
      } else {
        // A comment stays in its column where it can, which keeps those lined
        // up that were, and is at least two spaces from the code.
        final gap = comment - laidOut.length;
        _add("$laidOut${" " * (gap < 2 ? 2 : gap)}${raw.substring(comment)}");
      }
    }
    while (_lines.isNotEmpty && _lines.last.isEmpty) {
      _lines.removeLast();
    }
    return "${_lines.join("\n")}\n";
  }

  /// Puts a blank line before a block's header, and the comments over it.
  void _separate() {
    var at = _lines.length;
    while (at > 0 && _isComment[at - 1]) {
      at--;
    }
    if (at > 0 && _lines[at - 1].isNotEmpty) {
      _lines.insert(at, "");
      _isComment.insert(at, false);
    }
  }

  String _indent(int parentheses) => "  " * ((_inRepeat ? 1 : 0) + parentheses);

  static String _header(String code) {
    final match = presetHeaderLine.firstMatch(code);
    if (match == null) return code;
    return match[2] == null ? "[${match[1]}]" : "[${match[1]} ${match[2]}]";
  }

  /// A control's line with single spaces, its quoted labels left as they are.
  static String _outsideQuotes(String code) {
    final parts = code.split('"');
    for (var i = 0; i < parts.length; i += 2) {
      parts[i] = parts[i]
          .replaceAll(_spaces, " ")
          .replaceAll(RegExp(r" ?\.\. ?"), "..")
          .replaceAll(RegExp(r" ?= ?"), " = ")
          .replaceAll(RegExp(r" ?\| ?"), " | ");
      // A label has one space on each side of it.
      if (i > 0 && parts[i].isNotEmpty && !parts[i].startsWith(" ")) {
        parts[i] = " ${parts[i]}";
      }
      if (i < parts.length - 1 &&
          parts[i].isNotEmpty &&
          !parts[i].endsWith(" ")) {
        parts[i] = "${parts[i]} ";
      }
    }
    return parts.join('"');
  }

  static const Set<String> _wordOperators = {"and", "or", "not"};

  /// One line of a statement, which an open parenthesis may carry on.
  String _statement(String code, int number, StringBuffer? signature) {
    final tokens = tokenizePresetLine(code, number);
    if (_open == 0) {
      _last = null;
      _lastWasPrefix = false;
      if (tokens.first.text == "end") _inRepeat = false;
    }
    var closing = 0;
    while (closing < tokens.length && tokens[closing].text == ")") {
      closing++;
    }
    final depth = _open - closing;
    final out = StringBuffer(_indent(depth < 0 ? 0 : depth));
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      final text = token.text;
      final last = _last;
      // Whether it takes only what follows it: a minus sign or "not".
      final prefix = text == "not" || (text == "-" && !_endsValue(last));
      if (i > 0 && _spaced(last!, token)) out.write(" ");
      out.write(text);
      signature?.write("$text ");
      if (text == "(") _open++;
      if (text == ")") _open--;
      _last = token;
      _lastWasPrefix = prefix;
    }
    if (_open <= 0) {
      _open = 0;
      signature?.writeln();
    }
    final line = out.toString();
    if (tokens.first.text == "repeat") _inRepeat = true;
    return line;
  }

  static bool _endsValue(PresetToken? token) =>
      token != null &&
      (token.text == ")" ||
          token.kind == PresetTokenKind.number ||
          (token.kind == PresetTokenKind.name &&
              !_wordOperators.contains(token.text)));

  bool _spaced(PresetToken last, PresetToken next) {
    if (next.text == ")" || next.text == ",") return false;
    if (last.text == "(") return false;
    if (_lastWasPrefix && last.text == "-") return false;
    // A function's name and its parenthesis.
    if (next.text == "(") {
      return !(last.kind == PresetTokenKind.name &&
          !_wordOperators.contains(last.text));
    }
    return true;
  }
}
