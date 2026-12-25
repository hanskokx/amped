import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "language.dart";

/// A text controller that shows code in the colors of its [language], with
/// stretches of it marked.
class CodeController extends TextEditingController {
  CodeController({super.text, this._language = CodeLanguage.plain});

  CodeLanguage _language;

  CodeLanguage get language => _language;

  set language(CodeLanguage value) {
    if (identical(value, _language)) return;
    _language = value;
    _colored = null;
    notifyListeners();
  }

  // The text the colors were last worked out for.
  String? _colored;
  List<CodeSpan> _spans = const [];

  List<TextRange> _found = const [];
  int _current = -1;
  List<TextRange> _folded = const [];

  // The link pointed at, and the text it was found in.
  TextRange? _link;
  String? _linked;

  /// The stretch underlined as a link; it goes when the text changes.
  TextRange? get link => _linked == text ? _link : null;

  set link(TextRange? value) {
    if (value == link) return;
    _link = value;
    _linked = text;
    notifyListeners();
  }

  /// The colored stretches of the text, worked out once for each text.
  List<CodeSpan> get spans {
    if (_colored != text) {
      _colored = text;
      _spans = _language.highlight(text);
    }
    return _spans;
  }

  /// Takes the stretches of folded blocks out of sight.
  void showFolded(List<TextRange> folded) => _folded = folded;

  /// Marks the matches of a search, [current] being the one stood on.
  void showFound(List<TextRange> found, int current) {
    if (found.isEmpty && _found.isEmpty) return;
    _found = found;
    _current = current;
    notifyListeners();
  }

  /// The offset of a line and column (both from 1) in the text, or null when
  /// the text has no such place.
  int? offsetAt(int line, int column) {
    var at = 0;
    for (var i = 1; i < line; i++) {
      at = text.indexOf("\n", at);
      if (at < 0) return null;
      at++;
    }
    final offset = at + column - 1;
    return offset > text.length ? null : offset;
  }

  // Too small to take room, a line or a letter.
  static const TextStyle _hidden = TextStyle(
    fontSize: 0.001,
    height: 0.001,
    color: Color(0x00000000),
    backgroundColor: Color(0x00000000),
  );

  /// The stretches to style on top of the colors, by offset.
  @protected
  @mustCallSuper
  List<(int, int, TextStyle)> marks(BuildContext context, String source) => [
    for (final fold in _folded)
      if (fold.end <= source.length) (fold.start, fold.end, _hidden),
    for (final (i, found) in _found.indexed)
      if (found.end <= source.length)
        (
          found.start,
          found.end,
          TextStyle(
            backgroundColor: context.amped.hot.withValues(
              alpha: i == _current ? 0.5 : 0.2,
            ),
          ),
        ),
    if (link case final link? when link.end <= source.length)
      (
        link.start,
        link.end,
        const TextStyle(decoration: TextDecoration.underline),
      ),
  ];

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final source = text;
    final colored = <TextSpan>[];
    var at = 0;
    void plain(int end) {
      if (end > at) {
        colored.add(TextSpan(text: source.substring(at, end)));
        at = end;
      }
    }

    for (final span in spans) {
      plain(span.start);
      final color = context.amped.syntax[span.kind];
      colored.add(
        TextSpan(
          text: source.substring(span.start, span.end),
          style: color == null ? null : TextStyle(color: color),
        ),
      );
      at = span.end;
    }
    plain(source.length);
    return TextSpan(
      style: style,
      children: _cut(colored, marks(context, source)),
    );
  }

  // [spans] with the stretches of [marks] styled: a span is cut where a mark
  // starts or ends.
  List<TextSpan> _cut(
    List<TextSpan> spans,
    List<(int, int, TextStyle)> marks,
  ) {
    if (marks.isEmpty) return spans;
    final out = <TextSpan>[];
    var at = 0;
    for (final span in spans) {
      final text = span.text ?? "";
      var from = 0;
      while (from < text.length) {
        final here = at + from;
        var stop = text.length;
        var style = span.style;
        for (final (start, end, mark) in marks) {
          if (start <= here && here < end) {
            style = (style ?? const TextStyle()).merge(mark);
            if (end - at < stop) stop = end - at;
          } else if (start > here && start - at < stop) {
            stop = start - at;
          }
        }
        out.add(TextSpan(text: text.substring(from, stop), style: style));
        from = stop;
      }
      at += text.length;
    }
    return out;
  }
}
