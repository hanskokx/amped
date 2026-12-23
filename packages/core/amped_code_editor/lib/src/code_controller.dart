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

  /// The stretches to style on top of the colors, by offset.
  @protected
  List<(int, int, TextStyle)> marks(BuildContext context, String source) =>
      const [];

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final source = text;
    if (_colored != source) {
      _colored = source;
      _spans = _language.highlight(source);
    }
    final colored = <TextSpan>[];
    var at = 0;
    void plain(int end) {
      if (end > at) {
        colored.add(TextSpan(text: source.substring(at, end)));
        at = end;
      }
    }

    for (final span in _spans) {
      plain(span.start);
      final color = AmpedColors.syntax[span.kind];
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
