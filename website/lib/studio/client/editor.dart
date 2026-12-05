/// The code editor: the browser's own text box, which keeps its undo, its
/// selection and what screen readers know of it, with a colored copy of the
/// text behind its clear letters, and line numbers.
library;

import 'dart:js_interop';

import 'package:amped_preset/amped_preset.dart';
import 'package:universal_web/web.dart' as web;

import 'dom.dart';

const String _indent = '  ';

class StudioEditor {
  StudioEditor({required this.input, required this.colored, required this.numbers, required this.hint}) {
    listen(input, 'input', (_) {
      _paint();
      onInput?.call();
    });
    listen(input, 'scroll', (_) => _follow());
    listen(input, 'keydown', (event) => _key(event as web.KeyboardEvent));
    listen(input, 'blur', (_) => _leave(false));
  }

  final web.HTMLTextAreaElement input;
  final web.HTMLElement colored;
  final web.HTMLElement numbers;

  /// Where the editor says what Tab does.
  final web.HTMLElement hint;

  void Function()? onInput;

  /// The line and column to mark, both from 1.
  (int, int)? _error;

  /// Whether Escape was just pressed, so that Tab moves on.
  bool _leaving = false;

  String get text => input.value;

  /// Puts a whole new document in, with nothing to undo.
  set text(String value) {
    input.value = value;
    input.setSelectionRange(0, 0);
    input.scrollTop = 0;
    input.scrollLeft = 0;
    _error = null;
    _paint();
  }

  /// Changes the whole text as one edit, which undo takes back.
  void replaceAll(String value) {
    if (value == text) return;
    final line = caretLine, top = input.scrollTop;
    input.focus();
    input.setSelectionRange(0, input.value.length);
    _insert(value);
    final at = _offsetOf(line, 1);
    input.setSelectionRange(at, at);
    input.scrollTop = top;
  }

  /// The line the caret is on, from 1.
  int get caretLine => '\n'.allMatches(text.substring(0, input.selectionStart)).length + 1;

  void showError((int, int)? place) {
    if (place == _error) return;
    _error = place;
    _paint();
  }

  int _offsetOf(int line, int column) {
    final lines = text.split('\n');
    var offset = 0;
    final index = (line - 1).clamp(0, lines.length - 1);
    for (var i = 0; i < index; i++) {
      offset += lines[i].length + 1;
    }
    return offset + (column - 1).clamp(0, lines[index].length);
  }

  /// Puts the caret at [line] and [column] and brings them into view.
  void goTo(int line, int column) {
    input.focus();
    final at = _offsetOf(line, column);
    input.setSelectionRange(at, at);
    final height = _lineHeight;
    final top = (line - 1) * height;
    if (top < input.scrollTop || top > input.scrollTop + input.clientHeight - 2 * height) {
      input.scrollTop = top - input.clientHeight / 3;
    }
    if (column < 20) input.scrollLeft = 0;
    _follow();
    input.scrollIntoView(web.ScrollIntoViewOptions(block: 'nearest'));
  }

  double get _lineHeight => double.tryParse(web.window.getComputedStyle(input).lineHeight.replaceAll('px', '')) ?? 20;

  void _follow() {
    colored.style.transform = 'translate(${-input.scrollLeft}px, ${-input.scrollTop}px)';
    numbers.style.transform = 'translateY(${-input.scrollTop}px)';
  }

  void _paint() {
    final source = text;
    final spans = highlightPreset(source);
    final out = StringBuffer(), margin = StringBuffer();
    var offset = 0, span = 0, number = 0;
    for (final line in source.split('\n')) {
      number++;
      final end = offset + line.length;
      final error = _error?.$1 == number;
      // The place to point at: on a line-wide error, where its text starts.
      var column = -1;
      if (error) {
        column = _error!.$2 - 1;
        if (column <= 0) column = line.length - line.trimLeft().length;
        column = column.clamp(0, line.length);
      }
      out.write(error ? '<div class="line bad">' : '<div class="line">');
      var at = offset;

      /// Writes the text up to [to] in the color [kind], marking [column].
      void write(int to, PresetSpanKind? kind) {
        if (to <= at) return;
        if (kind != null) out.write('<span class="t-${kind.name}">');
        final mark = offset + column;
        if (column >= 0 && mark >= at && mark < to) {
          out
            ..write(escapeHtml(source.substring(at, mark)))
            ..write('<mark>${escapeHtml(source.substring(mark, mark + 1))}</mark>')
            ..write(escapeHtml(source.substring(mark + 1, to)));
        } else {
          out.write(escapeHtml(source.substring(at, to)));
        }
        if (kind != null) out.write('</span>');
        at = to;
      }

      while (span < spans.length && spans[span].start < end) {
        write(spans[span].start, null);
        write(spans[span].end.clamp(offset, end), spans[span].kind);
        span++;
      }
      write(end, null);
      // Past the end, where something is missing.
      if (error && column >= line.length) out.write('<mark> </mark>');
      // An empty line needs something to have a height.
      if (line.isEmpty && !error) out.write('​');
      out.write('</div>');
      margin.write(error ? '<div class="bad">$number</div>' : '<div>$number</div>');
      offset = end + 1;
    }
    colored.innerHTML = out.toString().toJS;
    numbers.innerHTML = margin.toString().toJS;
    _follow();
  }

  /// Types [value] over the selection, as the user would, so that undo knows
  /// of it. `execCommand` is the one way browsers offer to do that.
  void _insert(String value) {
    final done = value.isEmpty
        ? web.document.execCommand('delete')
        : web.document.execCommand('insertText', false, value);
    if (!done) {
      input.setRangeText(value, input.selectionStart, input.selectionEnd, 'end');
      _paint();
      onInput?.call();
    }
  }

  void _leave(bool value) {
    _leaving = value;
    hint.textContent = value
        ? 'Tab now moves to the next control.'
        : 'Tab indents. Press Esc, then Tab, to leave the editor.';
    hint.classList.toggle('active', value);
  }

  void _key(web.KeyboardEvent event) {
    if (event.isComposing) return;
    if (event.key == 'Escape') {
      _leave(true);
      return;
    }
    if (event.key == 'Shift') return;
    final leaving = _leaving;
    _leave(false);
    if (event.ctrlKey || event.metaKey || event.altKey) return;
    if (event.key == 'Tab') {
      if (leaving) return;
      event.preventDefault();
      _tab(event.shiftKey);
    } else if (event.key == 'Enter' && !event.shiftKey) {
      event.preventDefault();
      final before = text.substring(0, input.selectionStart);
      final line = before.substring(before.lastIndexOf('\n') + 1);
      var space = RegExp(r'^[ \t]*').firstMatch(line)![0]!;
      final trimmed = line.trim();
      final comment = presetCommentStart(trimmed);
      final code = comment < 0 ? trimmed : trimmed.substring(0, comment).trim();
      if (code.startsWith('repeat ') || '('.allMatches(code).length > ')'.allMatches(code).length) {
        space += _indent;
      }
      _insert('\n$space');
    }
  }

  void _tab(bool back) {
    final value = text;
    final start = input.selectionStart, end = input.selectionEnd;
    final several = value.substring(start, end).contains('\n');
    if (!back && !several) {
      _insert(_indent);
      return;
    }
    // Whole lines are shifted, from the first selected to the last.
    final from = start == 0 ? 0 : value.lastIndexOf('\n', start - 1) + 1;
    var to = value.indexOf('\n', end > start && value[end - 1] == '\n' ? end - 1 : end);
    if (to < 0) to = value.length;
    final lines = value.substring(from, to).split('\n');
    final shifted = [
      for (final line in lines)
        back ? line.replaceFirst(RegExp('^( {1,${_indent.length}}|\t)'), '') : (line.isEmpty ? line : '$_indent$line'),
    ];
    final result = shifted.join('\n');
    if (result == value.substring(from, to)) return;
    input.setSelectionRange(from, to);
    _insert(result);
    if (several) {
      input.setSelectionRange(from, from + result.length);
    } else {
      final moved = shifted.first.length - lines.first.length;
      final caret = (start + moved).clamp(from, from + result.length);
      input.setSelectionRange(caret, caret);
    }
  }
}
