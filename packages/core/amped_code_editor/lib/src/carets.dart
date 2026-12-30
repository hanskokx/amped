import "dart:async";
import "dart:math";

import "package:amped_highlight/amped_highlight.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "commands.dart";

/// Where a caret can be sent.
enum CaretMotion {
  left,
  right,
  wordLeft,
  wordRight,
  lineStart,
  lineEnd,
  up,
  down,
}

/// The carets of a text field beyond the one it has of its own, and the keys
/// of a code editor, which work on all of them.
///
/// The field's own selection is the primary one. Whatever else moves it or
/// changes the text (a click, a find) leaves that one caret alone.
class CodeCarets extends ChangeNotifier {
  CodeCarets(this.text, {this.comments = _slashes}) {
    text.addListener(_watch);
  }

  static CodeComments _slashes() => const CodeComments(line: "//");

  final TextEditingController text;

  /// How the text's language writes comments.
  final CodeComments Function() comments;

  List<TextSelection> _extras = const [];
  // The value the extra carets belong to.
  String _text = "";
  TextSelection _primary = const TextSelection.collapsed(offset: -1);

  /// The carets and selections besides the field's own.
  List<TextSelection> get extras => _extras;

  bool get several => _extras.isNotEmpty;

  /// Every selection, the primary one last.
  List<TextSelection> get all => [..._extras, text.selection];

  void _watch() {
    if (_extras.isEmpty) return;
    if (text.text == _text && _same(text.selection, _primary)) return;
    clear();
  }

  static bool _same(TextSelection a, TextSelection b) =>
      a.baseOffset == b.baseOffset && a.extentOffset == b.extentOffset;

  /// Back to the one caret.
  void clear() {
    if (_extras.isEmpty) return;
    _extras = const [];
    notifyListeners();
  }

  /// Takes [selections] as the carets, the last being the primary one. Ones
  /// that overlap become one.
  void select(List<TextSelection> selections) {
    final value = _merged(text.text, selections);
    _extras = value.$1;
    _text = text.text;
    _primary = value.$2;
    text.selection = value.$2;
    notifyListeners();
  }

  (List<TextSelection>, TextSelection) _merged(
    String source,
    List<TextSelection> selections,
  ) {
    var primary = selections.last;
    final sorted = [...selections]..sort((a, b) => a.start - b.start);
    final out = <TextSelection>[];
    for (final next in sorted) {
      final last = out.isEmpty ? null : out.last;
      final overlaps =
          last != null &&
          (next.start < last.end ||
              next.start == last.start ||
              (next.start == last.end &&
                  (next.isCollapsed || last.isCollapsed)));
      if (!overlaps) {
        out.add(next);
        continue;
      }
      final joined = TextSelection(
        baseOffset: last.start,
        extentOffset: max(last.end, next.end),
      );
      if (_same(primary, last) || _same(primary, next)) primary = joined;
      out.last = joined;
    }
    final at = out.indexWhere((s) => _same(s, primary));
    final mine = out.removeAt(at < 0 ? out.length - 1 : at);
    return (out, mine);
  }

  // The value with every selection replaced by what [change] says of it: the
  // stretch to replace and what with. Carets end after what was put in.
  TextEditingValue _replaced(
    TextEditingValue value,
    (int, int, String) Function(int index, TextSelection selection) change,
  ) {
    final selections = [..._extras, value.selection]
      ..sort((a, b) => a.start - b.start);
    final mine = selections.indexWhere((s) => _same(s, value.selection));
    final out = StringBuffer();
    final carets = <TextSelection>[];
    var read = 0;
    for (final (i, selection) in selections.indexed) {
      var (start, end, insert) = change(i, selection);
      start = start.clamp(read, value.text.length);
      end = end.clamp(start, value.text.length);
      out.write(value.text.substring(read, start));
      out.write(insert);
      carets.add(TextSelection.collapsed(offset: out.length));
      read = end;
    }
    out.write(value.text.substring(read));
    final primary = carets.removeAt(mine);
    final merged = _merged(out.toString(), [...carets, primary]);
    _extras = merged.$1;
    _text = out.toString();
    _primary = merged.$2;
    return TextEditingValue(text: _text, selection: merged.$2);
  }

  /// Types [typed] at every caret. As many lines as there are carets go one
  /// to each.
  void type(String typed) {
    text.value = _replaced(text.value, _typing(typed));
    notifyListeners();
  }

  (int, int, String) Function(int, TextSelection) _typing(String typed) {
    final lines = typed.split("\n");
    final spread = lines.length > 1 && lines.length == _extras.length + 1;
    return (i, s) => (s.start, s.end, spread ? lines[i] : typed);
  }

  /// Deletes at every caret what is selected, or else up to where [motion]
  /// takes it.
  void delete(CaretMotion motion) {
    final source = text.text;
    text.value = _replaced(text.value, (i, s) {
      if (!s.isCollapsed) return (s.start, s.end, "");
      final to = moved(source, s.baseOffset, motion);
      return (min(to, s.baseOffset), max(to, s.baseOffset), "");
    });
    notifyListeners();
  }

  /// Sends every caret where [motion] says; with [extend] what they pass is
  /// selected.
  void move(CaretMotion motion, {bool extend = false}) {
    final source = text.text;
    select([
      for (final s in all)
        if (extend)
          TextSelection(
            baseOffset: s.baseOffset,
            extentOffset: moved(source, s.extentOffset, motion),
          )
        else
          TextSelection.collapsed(
            offset:
                !s.isCollapsed &&
                    (motion == CaretMotion.left || motion == CaretMotion.right)
                ? (motion == CaretMotion.left ? s.start : s.end)
                : moved(source, s.extentOffset, motion),
          ),
    ]);
  }

  /// Where [motion] takes a caret at [offset] of [source].
  static int moved(String source, int offset, CaretMotion motion) {
    final word = RegExp("[A-Za-z_0-9]");
    final start = offset == 0 ? 0 : source.lastIndexOf("\n", offset - 1) + 1;
    var end = source.indexOf("\n", offset);
    if (end < 0) end = source.length;
    switch (motion) {
      case CaretMotion.left:
        return max(0, offset - 1);
      case CaretMotion.right:
        return min(source.length, offset + 1);
      case CaretMotion.wordLeft:
        var at = offset;
        while (at > 0 && !word.hasMatch(source[at - 1])) {
          at--;
        }
        while (at > 0 && word.hasMatch(source[at - 1])) {
          at--;
        }
        return at;
      case CaretMotion.wordRight:
        var at = offset;
        while (at < source.length && !word.hasMatch(source[at])) {
          at++;
        }
        while (at < source.length && word.hasMatch(source[at])) {
          at++;
        }
        return at;
      case CaretMotion.lineStart:
        return start;
      case CaretMotion.lineEnd:
        return end;
      case CaretMotion.up:
        if (start == 0) return 0;
        final above = start < 2 ? 0 : source.lastIndexOf("\n", start - 2) + 1;
        return min(above + offset - start, start - 1);
      case CaretMotion.down:
        if (end == source.length) return end;
        var next = source.indexOf("\n", end + 1);
        if (next < 0) next = source.length;
        return min(end + 1 + offset - start, next);
    }
  }

  /// Adds a caret on the line above the highest one, or with [down] below the
  /// lowest.
  void addVertical({required bool down}) {
    final selections = all..sort((a, b) => a.start - b.start);
    final from = (down ? selections.last : selections.first).extentOffset;
    final to = moved(
      text.text,
      from,
      down ? CaretMotion.down : CaretMotion.up,
    );
    final line = down ? CaretMotion.lineEnd : CaretMotion.lineStart;
    // No line that way.
    if (moved(text.text, from, line) ==
        moved(text.text, down ? text.text.length : 0, line)) {
      return;
    }
    select([...all, TextSelection.collapsed(offset: to)]);
  }

  /// Picks the word at the caret; with something picked, also the next place
  /// that says the same.
  void addNextOccurrence() {
    final selection = text.selection;
    if (!selection.isValid) return;
    if (selection.isCollapsed) {
      final word = wordAt(text.text, selection.baseOffset);
      if (!word.isCollapsed) select([..._extras, word]);
      return;
    }
    final picked = selection.textInside(text.text);
    final taken = {for (final s in all) s.start};
    var from = selection.end;
    for (var round = 0; round < 2; round++) {
      var at = text.text.indexOf(picked, from);
      while (at >= 0) {
        if (!taken.contains(at)) {
          return select([
            ...all,
            TextSelection(baseOffset: at, extentOffset: at + picked.length),
          ]);
        }
        at = text.text.indexOf(picked, at + picked.length);
      }
      from = 0;
    }
  }

  /// Picks every place that says what is picked, or the word at the caret.
  void selectAllOccurrences() {
    var selection = text.selection;
    if (!selection.isValid) return;
    if (selection.isCollapsed) {
      selection = wordAt(text.text, selection.baseOffset);
    }
    if (selection.isCollapsed) return;
    final picked = selection.textInside(text.text);
    final found = [
      for (final m in picked.allMatches(text.text))
        TextSelection(baseOffset: m.start, extentOffset: m.end),
    ];
    final mine = found.indexWhere((s) => s.start == selection.start);
    if (mine >= 0) found.add(found.removeAt(mine));
    select(found);
  }

  /// Puts a caret at the end of every line that is selected.
  void caretsAtLineEnds() {
    final selection = text.selection;
    if (!selection.isValid) return;
    final (start, end) = selectedLines(text.text, selection);
    var at = start;
    final ends = <TextSelection>[];
    for (final line in text.text.substring(start, end).split("\n")) {
      ends.add(TextSelection.collapsed(offset: at + line.length));
      at += line.length + 1;
    }
    select(ends);
  }

  /// Runs a command on lines: on those of one caret, or of carets on lines
  /// that follow each other, as a box of them does.
  void command(TextEditingValue Function(TextEditingValue value) run) {
    var value = text.value;
    if (several) {
      final selections = all..sort((a, b) => a.start - b.start);
      final between = value.text.substring(
        selections.first.start,
        selections.last.end,
      );
      if ("\n".allMatches(between).length < selections.length) {
        value = value.copyWith(
          selection: TextSelection(
            baseOffset: selections.first.start,
            // A caret at the start of a line stands on that line.
            extentOffset: selections.last.isCollapsed
                ? moved(value.text, selections.last.end, CaretMotion.lineEnd)
                : selections.last.end,
          ),
        );
      }
      clear();
    }
    text.value = run(value);
  }

  /// The field's formatter: what is typed or pasted goes to every caret, and
  /// [single] does what it does while there is only one.
  TextInputFormatter formatter([TextInputFormatter? single]) =>
      _CaretFormatter(this, single);

  /// The key, if it is one of a code editor's; whether it was taken.
  bool handleKey(KeyEvent event) {
    if (event is KeyUpEvent || !text.selection.isValid) return false;
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    final shift = keys.isShiftPressed;
    final alt = keys.isAltPressed;
    final command = keys.isMetaPressed || keys.isControlPressed;
    final vertical =
        key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown;
    final down = key == LogicalKeyboardKey.arrowDown;
    if (vertical && alt) {
      if (command) {
        addVertical(down: down);
      } else {
        this.command(
          shift
              ? (v) => duplicateLines(v, up: !down)
              : (v) => moveLines(v, down: down),
        );
      }
      return true;
    }
    if (alt && shift && key == LogicalKeyboardKey.keyI) {
      caretsAtLineEnds();
      return true;
    }
    if (alt && shift && key == LogicalKeyboardKey.keyA) {
      this.command((v) => toggleBlockComment(v, comments()));
      return true;
    }
    if (command && !alt && _commandKey(key, shift: shift)) return true;
    if (key == LogicalKeyboardKey.escape && several) {
      clear();
      return true;
    }
    return several && _editKey(key, shift: shift, alt: alt, command: command);
  }

  bool _commandKey(LogicalKeyboardKey key, {required bool shift}) {
    switch (key) {
      case LogicalKeyboardKey.keyD when !shift:
        addNextOccurrence();
      case LogicalKeyboardKey.keyL when shift:
      case LogicalKeyboardKey.f2:
        selectAllOccurrences();
      case LogicalKeyboardKey.keyL:
        clear();
        text.value = selectLine(text.value);
      case LogicalKeyboardKey.keyK when shift:
        command(deleteLines);
      case LogicalKeyboardKey.enter:
        clear();
        text.value = insertLine(text.value, above: shift);
      case LogicalKeyboardKey.bracketRight:
        command(indentLines);
      case LogicalKeyboardKey.bracketLeft:
        command(outdent);
      case LogicalKeyboardKey.slash:
        command((v) => toggleComment(v, comments()));
      case LogicalKeyboardKey.keyC || LogicalKeyboardKey.keyX:
        return copy(cut: key == LogicalKeyboardKey.keyX);
      case LogicalKeyboardKey.keyA:
        clear();
        return false;
      default:
        return false;
    }
    return true;
  }

  /// Copies, or cuts, what a plain text field would not: every selection, a
  /// line each, and with one caret and nothing selected its whole line. False
  /// where the field's own copy will do.
  bool copy({required bool cut}) {
    final source = text.text;
    if (several) {
      final selections = all..sort((a, b) => a.start - b.start);
      unawaited(
        Clipboard.setData(
          ClipboardData(
            text: selections.map((s) => s.textInside(source)).join("\n"),
          ),
        ),
      );
      if (cut) delete(CaretMotion.left);
      return true;
    }
    if (!text.selection.isCollapsed) return false;
    final (start, end) = selectedLines(source, text.selection);
    unawaited(
      Clipboard.setData(
        ClipboardData(text: "${source.substring(start, end)}\n"),
      ),
    );
    if (cut) command(deleteLines);
    return true;
  }

  // The keys that move and change at every caret.
  bool _editKey(
    LogicalKeyboardKey key, {
    required bool shift,
    required bool alt,
    required bool command,
  }) {
    final apple =
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS;
    final byWord = apple ? alt : command;
    final byLine = apple && command;
    final left = byLine
        ? CaretMotion.lineStart
        : (byWord ? CaretMotion.wordLeft : CaretMotion.left);
    final right = byLine
        ? CaretMotion.lineEnd
        : (byWord ? CaretMotion.wordRight : CaretMotion.right);
    final motion = switch (key) {
      LogicalKeyboardKey.arrowLeft => left,
      LogicalKeyboardKey.arrowRight => right,
      LogicalKeyboardKey.arrowUp => CaretMotion.up,
      LogicalKeyboardKey.arrowDown => CaretMotion.down,
      LogicalKeyboardKey.home => CaretMotion.lineStart,
      LogicalKeyboardKey.end => CaretMotion.lineEnd,
      _ => null,
    };
    if (motion != null) {
      move(motion, extend: shift);
      return true;
    }
    switch (key) {
      case LogicalKeyboardKey.backspace:
        delete(left);
      case LogicalKeyboardKey.delete:
        delete(right);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        type("\n");
      case LogicalKeyboardKey.tab when shift:
        this.command(outdent);
      case LogicalKeyboardKey.tab:
        type(indentStep);
      default:
        return false;
    }
    return true;
  }

  @override
  void dispose() {
    text.removeListener(_watch);
    super.dispose();
  }
}

class _CaretFormatter extends TextInputFormatter {
  _CaretFormatter(this.carets, this.single);

  final CodeCarets carets;
  final TextInputFormatter? single;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (carets.several && newValue.text != oldValue.text) {
      final was = oldValue.selection;
      final caret = newValue.selection.baseOffset;
      // Something typed or pasted over the primary selection.
      if (was.isValid && caret >= was.start && caret <= newValue.text.length) {
        final typed = newValue.text.substring(was.start, caret);
        final expected = oldValue.text.replaceRange(was.start, was.end, typed);
        if (expected == newValue.text) {
          return carets._replaced(oldValue, carets._typing(typed));
        }
      }
      carets.clear();
    }
    return single?.formatEditUpdate(oldValue, newValue) ?? newValue;
  }
}
