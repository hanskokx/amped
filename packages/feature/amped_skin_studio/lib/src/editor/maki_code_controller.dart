import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_maki/amped_maki_core.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "edits.dart";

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

/// A text controller that shows a script or a skin's XML in color, with its
/// problems underlined where the compiler put them.
class MakiCodeController extends CodeController {
  MakiCodeController({super.text, this._highlight = true, this._xml = false}) {
    _choose();
  }

  bool _highlight;
  bool _xml;

  /// Whether the text is XML, colored as such.
  bool get xml => _xml;

  set xml(bool value) {
    _xml = value;
    _choose();
  }

  /// Whether the text is a script, shown in color. Any other text is shown
  /// plain.
  bool get highlight => _highlight;

  set highlight(bool value) {
    _highlight = value;
    _choose();
  }

  void _choose() => language = _xml
      ? CodeLanguage.xml
      : (_highlight ? CodeLanguage.maki : CodeLanguage.plain);

  List<MakiDiagnostic> _problems = const [];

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
  List<(int, int, TextStyle)> marks(BuildContext context, String source) {
    final scheme = Theme.of(context).colorScheme;
    final colors = MakiSyntaxColors.studio;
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
    if (highlight && !xml && selection.isValid && selection.isCollapsed) {
      final pair = matchingBrackets(
        source,
        tokenizeMaki(source),
        selection.baseOffset,
      );
      if (pair != null) {
        final back = TextStyle(
          backgroundColor: scheme.primary.withValues(alpha: 0.3),
        );
        marks
          ..add((pair.$1, pair.$1 + 1, back))
          ..add((pair.$2, pair.$2 + 1, back));
      }
    }
    for (final d in [if (highlight || xml) ..._problems]) {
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
    return marks;
  }
}
