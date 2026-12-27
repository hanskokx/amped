import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_maki/amped_maki_core.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "edits.dart";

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

  CodeLanguage? _file;

  /// The language of a file that is neither a script nor XML, or null.
  CodeLanguage? get file => _file;

  set file(CodeLanguage? value) {
    _file = value;
    _choose();
  }

  void _choose() => language =
      _file ??
      (_xml
          ? CodeLanguage.xml
          : (_highlight ? CodeLanguage.maki : CodeLanguage.plain));

  List<MakiDiagnostic> _problems = const [];

  /// The problems to underline, by the line and column the compiler gave.
  List<MakiDiagnostic> get problems => _problems;

  set problems(List<MakiDiagnostic> value) {
    if (identical(value, _problems)) return;
    _problems = value;
    notifyListeners();
  }

  /// The offset of a line and column (both from 1) in the text, or null when
  /// the text has no such place.
  int? offsetOf(int line, int column) => offsetAt(line, column);

  @override
  List<(int, int, TextStyle)> marks(BuildContext context, String source) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.amped;
    final marks = super.marks(context, source);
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
              ? palette.bad
              : palette.hot,
        ),
      ));
    }
    return marks;
  }
}
