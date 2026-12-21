import "package:amped_maki/amped_maki_core.dart";
import "package:material_ui/material_ui.dart";

/// The colors a script's parts are shown in, taken from the theme.
class MakiSyntaxColors {
  const MakiSyntaxColors({
    required this.keyword,
    required this.type,
    required this.className,
    required this.number,
    required this.string,
    required this.comment,
    required this.preprocessor,
    required this.error,
    required this.warning,
  });

  factory MakiSyntaxColors.of(ColorScheme scheme) => MakiSyntaxColors(
    keyword: scheme.primary,
    type: scheme.tertiary,
    className: scheme.secondary,
    number: scheme.tertiary,
    string: scheme.secondary,
    comment: scheme.onSurface.withValues(alpha: 0.5),
    preprocessor: scheme.primary.withValues(alpha: 0.75),
    error: scheme.error,
    warning: scheme.tertiary,
  );

  final Color keyword;
  final Color type;
  final Color className;
  final Color number;
  final Color string;
  final Color comment;
  final Color preprocessor;
  final Color error;
  final Color warning;

  Color? forKind(MakiTokenKind kind) => switch (kind) {
    MakiTokenKind.keyword => keyword,
    MakiTokenKind.type => type,
    MakiTokenKind.className => className,
    MakiTokenKind.number => number,
    MakiTokenKind.string => string,
    MakiTokenKind.comment => comment,
    MakiTokenKind.preprocessor => preprocessor,
    MakiTokenKind.identifier || MakiTokenKind.operator => null,
  };
}

/// A text controller that shows a script in color, with its problems
/// underlined where the compiler put them.
class MakiCodeController extends TextEditingController {
  MakiCodeController({super.text, this.highlight = true});

  /// Whether the text is a script, shown in color. Any other text is shown
  /// plain.
  bool highlight;

  List<MakiDiagnostic> _problems = const [];

  // The text the tokens were made for.
  String? _tokenized;
  List<MakiToken> _tokens = const [];

  /// The problems to underline, by the line and column the compiler gave.
  List<MakiDiagnostic> get problems => _problems;

  set problems(List<MakiDiagnostic> value) {
    if (identical(value, _problems)) return;
    _problems = value;
    notifyListeners();
  }

  /// The offset of a line and column (both from 1) in the text, or null when
  /// the text has no such place.
  int? offsetOf(int line, int column) {
    var at = 0;
    for (var i = 1; i < line; i++) {
      at = text.indexOf("\n", at);
      if (at < 0) return null;
      at++;
    }
    final offset = at + column - 1;
    return offset > text.length ? null : offset;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final colors = MakiSyntaxColors.of(Theme.of(context).colorScheme);
    final source = text;
    if (!highlight) return TextSpan(style: style, text: source);
    if (_tokenized != source) {
      _tokenized = source;
      _tokens = tokenizeMaki(source);
    }
    // The stretches to underline, by offset, with their color.
    final marks = <(int, int, Color)>[];
    for (final d in _problems) {
      final line = d.line;
      final column = d.column;
      if (line == null || column == null) continue;
      final start = offsetOf(line, column);
      if (start == null) continue;
      final length = (d.length ?? 1).clamp(1, source.length - start);
      if (start >= source.length) continue;
      marks.add((
        start,
        start + length,
        d.severity == MakiSeverity.error ? colors.error : colors.warning,
      ));
    }
    final spans = <TextSpan>[];
    var at = 0;
    void plain(int end) {
      if (end > at) {
        spans.add(TextSpan(text: source.substring(at, end)));
        at = end;
      }
    }

    for (final token in _tokens) {
      plain(token.start);
      spans.add(
        TextSpan(
          text: token.text(source),
          style: TextStyle(color: colors.forKind(token.kind)),
        ),
      );
      at = token.end;
    }
    plain(source.length);
    if (marks.isEmpty) return TextSpan(style: style, children: spans);
    return TextSpan(style: style, children: _underline(spans, marks));
  }

  /// [spans] with the stretches of [marks] underlined: a span is cut where a
  /// mark starts or ends.
  List<TextSpan> _underline(
    List<TextSpan> spans,
    List<(int, int, Color)> marks,
  ) {
    final out = <TextSpan>[];
    var at = 0;
    for (final span in spans) {
      final text = span.text ?? "";
      var from = 0;
      while (from < text.length) {
        final here = at + from;
        (int, int, Color)? mark;
        for (final m in marks) {
          if (m.$1 <= here && here < m.$2) {
            mark = m;
            break;
          }
        }
        var stop = text.length;
        for (final m in marks) {
          if (m.$1 > here && m.$1 - at < stop) stop = m.$1 - at;
          if (mark != null && m == mark && m.$2 - at < stop) stop = m.$2 - at;
        }
        final style = mark == null
            ? span.style
            : (span.style ?? const TextStyle()).copyWith(
                decoration: TextDecoration.underline,
                decorationStyle: TextDecorationStyle.wavy,
                decorationColor: mark.$3,
              );
        out.add(TextSpan(text: text.substring(from, stop), style: style));
        from = stop;
      }
      at += text.length;
    }
    return out;
  }
}
