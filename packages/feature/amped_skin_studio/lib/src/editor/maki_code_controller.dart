import "package:amped_maki/amped_maki_core.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "edits.dart";
import "xml_tokens.dart";

/// The colors a script's parts are shown in.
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

  /// The visualizer studio's colors for code.
  static final MakiSyntaxColors studio = MakiSyntaxColors(
    keyword: AmpedColors.syntax["keyword"]!,
    type: AmpedColors.syntax["property"]!,
    className: AmpedColors.syntax["function"]!,
    number: AmpedColors.syntax["number"]!,
    string: AmpedColors.syntax["string"]!,
    comment: AmpedColors.syntax["comment"]!,
    preprocessor: AmpedColors.syntax["header"]!,
    error: AmpedColors.bad,
    warning: AmpedColors.hot,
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
  MakiCodeController({super.text, this.highlight = true, this.xml = false});

  /// Whether the text is XML, colored as such.
  bool xml;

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

  List<TextRange> _found = const [];
  int _current = -1;

  List<TextRange> _folded = const [];

  /// Takes the stretches of folded blocks out of sight.
  void showFolded(List<TextRange> folded) {
    if (folded.length == _folded.length &&
        Iterable<int>.generate(folded.length).every(
          (i) => folded[i] == _folded[i],
        )) {
      return;
    }
    _folded = folded;
  }

  /// Marks the matches of a search, [current] being the one stood on.
  void showFound(List<TextRange> found, int current) {
    if (found.isEmpty && _found.isEmpty) return;
    _found = found;
    _current = current;
    notifyListeners();
  }

  // The tokens of the text as it is.
  List<MakiToken> get _tokensNow {
    if (_tokenized != text) {
      _tokenized = text;
      _tokens = xml ? tokenizeXml(text) : tokenizeMaki(text);
    }
    return _tokens;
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

  // Too small to take room, a line or a letter.
  static const TextStyle _hidden = TextStyle(
    fontSize: 0.001,
    height: 0.001,
    color: Color(0x00000000),
    backgroundColor: Color(0x00000000),
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final colors = MakiSyntaxColors.studio;
    final source = text;
    // The stretches to mark, by offset, with what marks them.
    final marks = <(int, int, TextStyle)>[
      for (final fold in _folded)
        if (fold.end <= source.length) (fold.start, fold.end, _hidden),
    ];
    for (final (i, found) in _found.indexed) {
      if (found.end > source.length) continue;
      final alpha = i == _current ? 0.5 : 0.2;
      marks.add((
        found.start,
        found.end,
        TextStyle(backgroundColor: scheme.tertiary.withValues(alpha: alpha)),
      ));
    }
    if (!highlight && !xml) {
      return TextSpan(
        style: style,
        children: _mark([TextSpan(text: source)], marks),
      );
    }
    final tokens = _tokensNow;
    if (!xml && selection.isValid && selection.isCollapsed) {
      final pair = matchingBrackets(source, tokens, selection.baseOffset);
      if (pair != null) {
        final back = TextStyle(
          backgroundColor: scheme.primary.withValues(alpha: 0.3),
        );
        marks
          ..add((pair.$1, pair.$1 + 1, back))
          ..add((pair.$2, pair.$2 + 1, back));
      }
    }
    for (final d in _problems) {
      final line = d.line;
      final column = d.column;
      if (line == null || column == null) continue;
      final start = offsetOf(line, column);
      if (start == null || start >= source.length) continue;
      final length = (d.length ?? 1).clamp(1, source.length - start);
      marks.add((
        start,
        start + length,
        TextStyle(
          decoration: TextDecoration.underline,
          decorationStyle: TextDecorationStyle.wavy,
          decorationColor: d.severity == MakiSeverity.error
              ? colors.error
              : colors.warning,
        ),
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

    for (final token in tokens) {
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
    return TextSpan(style: style, children: _mark(spans, marks));
  }

  /// [spans] with the stretches of [marks] styled: a span is cut where a mark
  /// starts or ends.
  List<TextSpan> _mark(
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
