/// One thing a language offers to write at the caret.
class CodeCompletion {
  const CodeCompletion(
    this.label, {
    this.detail = "",
    String? insertText,
    this.caretBack = 0,
  }) : insertText = insertText ?? label;

  final String label;

  /// What it is, shown beside the label.
  final String detail;
  final String insertText;

  /// How far before the end of the inserted text the caret goes. More can be
  /// offered there, so the list is asked for again.
  final int caretBack;
}

/// The completions at an offset, replacing the text from [start] to it.
typedef CodeCompletions = ({int start, List<CodeCompletion> items});

/// The call the caret is in.
class CodeSignature {
  const CodeSignature({
    required this.label,
    required this.parameters,
    required this.active,
    this.description,
  });

  final String label;
  final List<String> parameters;

  /// The parameter the caret is at.
  final int active;
  final String? description;
}

/// What a language knows beyond its colors. What is left null is not offered.
class CodeAssist {
  const CodeAssist({
    this.completions,
    this.signature,
    this.hover,
    this.goToDefinition,
    this.findReferences,
    this.rename,
    this.canRename,
  });

  /// The completions at [offset], null when there are none. [asked] is true
  /// when the person asked for them by key and false while they type.
  final CodeCompletions? Function(int offset, {required bool asked})?
  completions;

  final CodeSignature? Function(int offset)? signature;

  /// What is said about the name at [offset].
  final String? Function(int offset)? hover;

  final void Function(int offset)? goToDefinition;
  final void Function(int offset)? findReferences;
  final void Function(int offset)? rename;

  /// Whether what is at an offset has a name [rename] can change.
  final bool Function(int offset)? canRename;
}
