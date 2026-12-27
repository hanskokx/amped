import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_preset/amped_preset.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "../model/session.dart";
import "code_controller.dart";

export "package:amped_code_editor/amped_code_editor.dart" show codeMetrics;

/// The preset's code: the studios' shared editor over the document.
class CodeBox extends StatefulWidget {
  const CodeBox({required this.session, required this.wrap, super.key});

  final StudioSession session;
  final bool wrap;

  @override
  State<CodeBox> createState() => _CodeBoxState();
}

class _CodeBoxState extends State<CodeBox> implements EditorHandle {
  final GlobalKey<CodeEditorState> _editor = GlobalKey<CodeEditorState>();
  final FocusNode _focus = FocusNode(debugLabel: "Preset code");

  PresetCodeController get _code => widget.session.document.code;

  static final CodeEditorStrings _strings = CodeEditorStrings(
    editor: "Preset code",
    find: "Find",
    replaceWith: "Replace with",
    noMatches: "No matches",
    matchCount: (current, count) => "$current of $count",
    matchCase: "Match case",
    previousMatch: "Previous match",
    nextMatch: "Next match",
    replace: "Replace",
    replaceAll: "Replace all",
    close: "Close",
    goToLine: "Go to line",
    fold: "Fold",
    unfold: "Unfold",
    suggestions: "Suggestions",
    parameterHints: "Parameter hints",
    cut: "Cut",
    copy: "Copy",
    paste: "Paste",
    selectAll: "Select all",
  );

  int? _shownError;

  @override
  void initState() {
    super.initState();
    widget.session.editor = this;
    _focus.addListener(_focusChanged);
    _code.addListener(_changed);
  }

  @override
  void didUpdateWidget(CodeBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.document.code.removeListener(_changed);
      if (oldWidget.session.editor == this) oldWidget.session.editor = null;
      widget.session.editor = this;
      _code.addListener(_changed);
    }
  }

  @override
  void dispose() {
    if (widget.session.editor == this) widget.session.editor = null;
    _code.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (!_focus.hasFocus) widget.session.editorBlurred();
  }

  // The line with the error is drawn by the editor, which is told of it here.
  void _changed() {
    if (mounted && _shownError != _code.errorLine) setState(() {});
  }

  @override
  void focus() => _focus.requestFocus();

  @override
  void goTo(int line, int column) => _editor.currentState?.goTo(
    PresetCodeController.offsetOf(_code.text, line, column),
  );

  PresetLanguageService get _service => PresetLanguageService(_code.text);

  CodeCompletions? _completions(int offset, {required bool asked}) {
    final found = _service.completionsAt(offset);
    // Offered as the person types a name; by hand anywhere.
    if (found.items.isEmpty || (!asked && found.start == offset)) return null;
    return (
      start: found.start,
      items: [
        for (final c in found.items)
          CodeCompletion(
            c.label,
            detail: c.detail,
            insertText: c.insertText,
          ),
      ],
    );
  }

  CodeSignature? _signature(int offset) {
    final call = _service.callAt(offset);
    if (call == null) return null;
    return CodeSignature(
      label: call.label,
      parameters: call.parameters,
      active: call.active,
    );
  }

  void _goToDefinition(int offset) {
    final found = _service.definitionAt(offset);
    if (found != null) _editor.currentState?.goTo(found.offset);
  }

  @override
  Widget build(BuildContext context) {
    _shownError = _code.errorLine;
    return EditorThemeScope(
      child: CodeEditor(
        key: _editor,
        controller: _code,
        strings: _strings,
        focusNode: _focus,
        undoController: widget.session.history,
        wrap: widget.wrap,
        errorLine: _code.errorLine,
        problemPlaces: [?_code.errorPlace],
        onTab: PresetCodeController.tab,
        onNewLine: PresetCodeController.newLine,
        assist: CodeAssist(
          completions: _completions,
          signature: _signature,
          hover: (offset) {
            final said = _service.hoverAt(offset);
            if (said == null) return null;
            if (said.comment.isEmpty) return CodeHover(docs: said.text);
            // The declaration as code, and what was written of it under it.
            return CodeHover(
              code: said.text,
              docs: said.comment,
              language: CodeLanguage.preset,
            );
          },
          goToDefinition: _goToDefinition,
        ),
      ),
    );
  }
}
