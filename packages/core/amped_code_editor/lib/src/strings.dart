/// What the code editor says, in the language of the studio around it.
class CodeEditorStrings {
  const CodeEditorStrings({
    required this.editor,
    required this.find,
    required this.replaceWith,
    required this.noMatches,
    required this.matchCount,
    required this.matchCase,
    required this.previousMatch,
    required this.nextMatch,
    required this.replace,
    required this.replaceAll,
    required this.close,
    required this.goToLine,
    required this.fold,
    required this.unfold,
    required this.suggestions,
    required this.parameterHints,
    required this.cut,
    required this.copy,
    required this.paste,
    required this.selectAll,
    this.editColor,
    this.rename,
    this.goToDefinition,
    this.findReferences,
  });

  /// The name of the editor, for assistive technology.
  final String editor;
  final String find;
  final String replaceWith;
  final String noMatches;
  final String Function(int current, int count) matchCount;
  final String matchCase;
  final String previousMatch;
  final String nextMatch;
  final String replace;
  final String replaceAll;
  final String close;
  final String goToLine;
  final String fold;
  final String unfold;
  final String suggestions;
  final String parameterHints;
  final String cut;
  final String copy;
  final String paste;
  final String selectAll;

  /// The name of the color swatch beside a line.
  final String Function(int line)? editColor;

  /// What the menu calls what can be done with a name; null leaves it out.
  final String? rename;
  final String? goToDefinition;
  final String? findReferences;
}
