import "dart:async";

import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_maki/amped_maki_core.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "../graphics/paint_state.dart";
import "../panels/file_dialogs.dart";
import "color_popup.dart";
import "edits.dart";
import "maki_code_controller.dart";
import "skin_colors.dart";

/// A request to put the caret at a line and column (both from 1).
class EditorReveal {
  EditorReveal(this.path, this.line, this.column);

  final String path;
  final int line;
  final int column;

  /// Whether an editor has gone there, so a tab opened again stays where the
  /// person left it.
  bool taken = false;
}

/// What the studio can ask the editor to do, from its command palette.
enum EditorCommand {
  find,
  goToDefinition,
  findReferences,
  parameterHints,
  toggleComment,
  goToLine,
  renameSymbol,
}

/// A request for the editor showing [path] to run a command, taken once.
class EditorRequest {
  EditorRequest(this.path, this.command);

  final String path;
  final EditorCommand command;
  bool taken = false;
}

/// The editor of one script: line numbers, colors, problems underlined,
/// completion and the keys a code editor has.
///
/// [text] and [onChanged] make it a controlled editor: it shows [text] and
/// says when the person changes it.
class MakiCodeEditor extends StatefulWidget {
  const MakiCodeEditor({
    required this.path,
    required this.text,
    required this.onChanged,
    required this.problems,
    required this.service,
    this.isScript = true,
    this.wrap = false,
    this.reveal,
    this.onSave,
    this.onCompile,
    this.onFormat,
    this.breakpoints = const {},
    this.onToggleBreakpoint,
    this.currentLine,
    this.onGoTo,
    this.onShowReference,
    this.linkAt,
    this.onFollow,
    this.describeLink,
    this.onFindReferences,
    this.renameable,
    this.onRename,
    this.describe,
    this.describeClass,
    this.request,
    this.xml,
    this.onCaret,
    this.paint,
    super.key,
  });

  /// The file the text is of.
  final String path;
  final String text;
  final ValueChanged<String> onChanged;

  /// The problems to underline.
  final List<MakiDiagnostic> problems;

  /// What completes where the caret is; null for a file with no scripts.
  final MakiLanguageService? Function() service;

  /// Whether the text is a script: shown in color and completed.
  final bool isScript;

  /// Whether long lines go on to the next row.
  final bool wrap;

  /// A place to bring the caret to, with the line and column from 1. A new
  /// request moves it, even to the same place.
  final EditorReveal? reveal;

  final VoidCallback? onSave;
  final VoidCallback? onCompile;
  final VoidCallback? onFormat;

  /// The lines, from 1, with a breakpoint.
  final Set<int> breakpoints;

  /// Says a line number was tapped.
  final ValueChanged<int>? onToggleBreakpoint;

  /// The line a script is stopped at.
  final int? currentLine;

  /// Says a place was asked for: where a name is declared.
  final void Function(String path, int line, int column)? onGoTo;

  /// Shows a class of the language in the reference.
  final ValueChanged<String>? onShowReference;

  /// What an attribute at an offset of a skin's XML leads to.
  final SkinXmlLink? Function(int offset)? linkAt;

  /// What a link of a skin's XML leads to, to show before it is followed.
  final SkinXmlDoc Function(SkinXmlLink link)? describeLink;

  /// Says a link of a skin's XML was followed.
  final ValueChanged<SkinXmlLink>? onFollow;

  /// Says the uses of the name at an offset were asked for.
  final ValueChanged<int>? onFindReferences;

  /// The name at an offset that can be renamed, and how it is.
  final String? Function(int offset)? renameable;
  final void Function(int offset, String to)? onRename;

  /// What a member of a class of the language is for, said with its
  /// parameters.
  final String? Function(String className, String member)? describe;

  /// What an object of a class of the language is.
  final String? Function(String className)? describeClass;

  /// A command to run; a new request runs it again.
  final EditorRequest? request;

  /// What completes at an offset of the text, for a skin's XML: the text is
  /// then colored as XML. Null for any other text.
  final SkinXmlSuggestions Function(String text, int offset)? xml;

  /// Told where the caret is after it moves.
  final ValueChanged<int>? onCaret;

  /// Where the swatches the person keeps are, for the color popup.
  final PaintState? paint;

  @override
  State<MakiCodeEditor> createState() => _MakiCodeEditorState();
}

class _MakiCodeEditorState extends State<MakiCodeEditor> {
  // With a caret from the start: the undo history keeps no text without one,
  // and a color may be picked or the file formatted before it is clicked.
  late final MakiCodeController _controller = MakiCodeController(
    text: widget.text,
  )..selection = const TextSelection.collapsed(offset: 0);
  final GlobalKey<CodeEditorState> _editor = GlobalKey<CodeEditorState>();

  @override
  void initState() {
    super.initState();
    _apply();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reveal();
      _obey();
    });
  }

  void _apply() {
    _controller.problems = widget.problems;
    _controller.highlight = widget.isScript;
    _controller.xml = widget.xml != null;
    _controller.file = switch (widget.path.split("/").last.toLowerCase()) {
      "pledit.txt" => CodeLanguage.ini,
      "viscolor.txt" => CodeLanguage.visColors,
      _ => null,
    };
  }

  void _obey() {
    final request = widget.request;
    final editor = _editor.currentState;
    if (request == null || request.taken || request.path != widget.path) return;
    if (editor == null) return;
    request.taken = true;
    editor.focus();
    switch (request.command) {
      case EditorCommand.find:
        editor.openFind();
      case EditorCommand.goToDefinition:
        editor.goToDefinition();
      case EditorCommand.findReferences:
        editor.findReferences();
      case EditorCommand.parameterHints:
        editor.showParameters();
      case EditorCommand.toggleComment:
        editor.toggleLineComment();
      case EditorCommand.goToLine:
        editor.askLine();
      case EditorCommand.renameSymbol:
        editor.renameSymbol();
    }
  }

  void _reveal() {
    final reveal = widget.reveal;
    if (reveal == null || reveal.taken || reveal.path != widget.path) return;
    final at = _controller.offsetOf(reveal.line, reveal.column);
    final editor = _editor.currentState;
    if (at == null || editor == null) return;
    reveal.taken = true;
    editor.goTo(at);
  }

  @override
  void didUpdateWidget(MakiCodeEditor old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      _controller.value = TextEditingValue(text: widget.text);
    } else if (widget.text != _controller.text) {
      // Changed from outside: a format, say. The caret stays where it was.
      final caret = _controller.selection.baseOffset;
      _controller.value = TextEditingValue(
        text: widget.text,
        selection: TextSelection.collapsed(
          offset: caret.clamp(0, widget.text.length),
        ),
      );
    }
    _apply();
    if (!identical(widget.reveal, old.reveal) ||
        !identical(widget.request, old.request)) {
      // The editor is told while it is being rebuilt, so it acts after.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _reveal();
        _obey();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Map<int, Color> _swatches(String text) => {
    for (final c in skinColorsIn(widget.path, text)) c.line: Color(c.color),
  };

  void _editColor(int line, Rect anchor) {
    final found = skinColorsIn(
      widget.path,
      _controller.text,
    ).where((c) => c.line == line).firstOrNull;
    if (found == null) return;
    final caret = _controller.selection.baseOffset;
    unawaited(
      showColorPopup(
        context,
        anchor: anchor,
        color: found.color,
        kept: widget.paint,
        onChanged: (color) => _writeColor(line, color),
        onSettled: () => _settleColor(caret),
      ).whenComplete(() => _settleColor(caret)),
    );
  }

  void _writeColor(int line, int color) {
    if (!mounted) return;
    final before = _controller.text;
    final text = withSkinColor(widget.path, before, line, color);
    if (text == before) return;
    // Without a caret, the undo history passes the text by: the colors gone
    // through in a drag are not steps to undo.
    _controller.value = TextEditingValue(text: text);
    widget.onChanged(text);
  }

  // Gives the caret back after a color is picked, which makes the text as it
  // then is one step of the undo history.
  void _settleColor(int caret) {
    if (!mounted || _controller.selection.isValid) return;
    _controller.selection = TextSelection.collapsed(
      offset: caret.clamp(0, _controller.text.length),
    );
  }

  CodeCompletions? _completions(int offset, {required bool asked}) {
    final text = _controller.text;
    final xml = widget.xml;
    if (xml != null) {
      // Offered as a name is typed, after `<` and inside new quotes; by hand
      // anywhere.
      final found = xml(text, offset);
      final last = offset > 0 ? text[offset - 1] : "";
      if (!asked && found.start == offset && last != "<" && last != '"') {
        return null;
      }
      return (
        start: found.start,
        items: [
          for (final c in found.completions)
            CodeCompletion(
              c.label,
              detail: MakiCompletion(
                c.label,
                switch (c.kind) {
                  SkinXmlCompletionKind.element ||
                  SkinXmlCompletionKind.closingTag =>
                    MakiCompletionKind.className,
                  SkinXmlCompletionKind.attribute => MakiCompletionKind.member,
                  SkinXmlCompletionKind.value => MakiCompletionKind.variable,
                },
              ).detail,
              insertText: c.insertText,
              caretBack: c.caretBack,
            ),
        ],
      );
    }
    var start = offset;
    while (start > 0 && RegExp("[A-Za-z_0-9]").hasMatch(text[start - 1])) {
      start--;
    }
    final afterDot = start > 0 && text[start - 1] == ".";
    // Offered as the person types a name or after a dot; by hand anywhere.
    if (!widget.isScript || (!asked && start == offset && !afterDot)) {
      return null;
    }
    final found =
        widget.service()?.completionsAt(widget.path, offset) ?? const [];
    return (
      start: start,
      items: [
        for (final c in found)
          CodeCompletion(c.label, detail: c.detail, insertText: c.insertText),
      ],
    );
  }

  CodeSignature? _signature(int offset) {
    final found = widget.service()?.signatureAt(widget.path, offset);
    if (found == null) return null;
    return CodeSignature(
      label: found.label,
      parameters: found.parameters,
      active: found.active,
      description: switch ((found.className, found.member)) {
        (final name?, final member?) => widget.describe?.call(name, member),
        _ => null,
      },
    );
  }

  // Asks for a new name for what is at [offset].
  Future<void> _rename(int offset) async {
    final name = widget.renameable?.call(offset);
    if (name == null) return;
    final l10n = SkinStudioLocalizations.of(context);
    final to = await askFileName(
      context,
      title: l10n.skinStudioRenameSymbol,
      body: l10n.skinStudioRenameSymbolBody(name),
      confirm: l10n.skinStudioRenameConfirm,
      cancel: l10n.skinStudioCancel,
      initial: name,
    );
    if (to == null || to == name || !mounted) return;
    widget.onRename?.call(offset, to);
  }

  // The name or `#include` of a script that has somewhere to go.
  TextRange? _scriptLink(int offset) {
    final service = widget.service();
    if (service?.definitionAt(widget.path, offset) == null &&
        (widget.onShowReference == null ||
            service?.hoverAt(widget.path, offset)?.className == null)) {
      return null;
    }
    for (final token in tokenizeMaki(_controller.text)) {
      if (token.start <= offset && offset <= token.end) {
        if (token.kind == MakiTokenKind.identifier ||
            token.kind == MakiTokenKind.preprocessor) {
          return TextRange(start: token.start, end: token.end);
        }
      }
    }
    return null;
  }

  // What the name is, what the scripts and the reference say of it.
  CodeHover? _scriptHover(int offset) {
    final found = widget.service()?.hoverAt(widget.path, offset);
    if (found == null) return null;
    final about = switch ((found.className, found.member)) {
      (final name?, final member?) => widget.describe?.call(name, member),
      (final name?, null) => widget.describeClass?.call(name),
      _ => null,
    };
    return CodeHover(
      code: found.code,
      docs: [?found.comment, ?about].join("\n\n"),
      footnote: found.where ?? "",
    );
  }

  // What a link of a skin's XML leads to.
  CodeHover? _xmlHover(int offset) {
    final link = widget.linkAt?.call(offset);
    final found = link == null ? null : widget.describeLink?.call(link);
    if (link == null || found == null) return null;
    return CodeHover(
      code: found.code,
      docs: found.comment ?? "",
      footnote: link.path,
      language: CodeLanguage.xml,
    );
  }

  // What the section of a skin's text file pointed at is for.
  CodeHover? _sectionHover(int offset) {
    final text = _controller.text;
    final found = skinSectionAt(widget.path, text, offset);
    if (found == null) return null;
    final (:section, :number) = found;
    final l10n = SkinStudioLocalizations.of(context);
    final start = offset == 0 ? 0 : text.lastIndexOf("\n", offset - 1) + 1;
    final end = text.indexOf("\n", offset);
    return CodeHover(
      code: text.substring(start, end < 0 ? text.length : end).trim(),
      docs: switch (section) {
        SkinSection.text => l10n.skinStudioSectionText,
        SkinSection.misc => l10n.skinStudioSectionMisc,
        SkinSection.visBackground => l10n.skinStudioSectionVisBackground(
          number,
        ),
        SkinSection.visDots => l10n.skinStudioSectionVisDots(number),
        SkinSection.visSpectrum => l10n.skinStudioSectionVisSpectrum(
          number,
          number - 2,
        ),
        SkinSection.visScope => l10n.skinStudioSectionVisScope(
          number,
          number - 18,
        ),
        SkinSection.visPeaks => l10n.skinStudioSectionVisPeaks(number),
      },
      footnote: widget.path,
      language: _controller.language,
    );
  }

  CodeAssist _assist() {
    final script = widget.isScript;
    return CodeAssist(
      completions: _completions,
      signature: script ? _signature : null,
      hover: script
          ? _scriptHover
          : _controller.file != null
          ? _sectionHover
          : widget.linkAt == null
          ? null
          : _xmlHover,
      goToDefinition: script
          ? (offset) {
              final service = widget.service();
              final at = service?.definitionAt(widget.path, offset);
              if (at != null) {
                return widget.onGoTo?.call(at.path, at.line, at.column);
              }
              // What the language has of its own is told of in the reference.
              final name = service?.hoverAt(widget.path, offset)?.className;
              if (name != null) widget.onShowReference?.call(name);
            }
          : widget.linkAt == null
          ? null
          : (offset) {
              final link = widget.linkAt?.call(offset);
              if (link != null) widget.onFollow?.call(link);
            },
      linkAt: script
          ? _scriptLink
          : widget.linkAt == null
          ? null
          : (offset) {
              final link = widget.linkAt?.call(offset);
              if (link == null) return null;
              return TextRange(
                start: link.start,
                end: link.start + link.length,
              );
            },
      findReferences: script
          ? (offset) => widget.onFindReferences?.call(offset)
          : null,
      rename: script || widget.xml != null
          ? (offset) => unawaited(_rename(offset))
          : null,
      canRename: (offset) => widget.renameable?.call(offset) != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final material = MaterialLocalizations.of(context);
    return EditorThemeScope(
      child: CodeEditor(
        key: _editor,
        controller: _controller,
        documentKey: widget.path,
        strings: CodeEditorStrings(
          editor: l10n.skinStudioEditor,
          find: l10n.skinStudioFind,
          replaceWith: l10n.skinStudioReplaceWith,
          noMatches: l10n.skinStudioNoMatches,
          matchCount: l10n.skinStudioMatchCount,
          matchCase: l10n.skinStudioMatchCase,
          previousMatch: l10n.skinStudioFindPrevious,
          nextMatch: l10n.skinStudioFindNext,
          replace: l10n.skinStudioReplace,
          replaceAll: l10n.skinStudioReplaceAll,
          close: l10n.skinStudioClose,
          goToLine: l10n.skinStudioGoToLine,
          fold: l10n.skinStudioFold,
          unfold: l10n.skinStudioUnfold,
          suggestions: l10n.skinStudioSuggestions,
          parameterHints: l10n.skinStudioParameterHints,
          cut: material.cutButtonLabel,
          copy: material.copyButtonLabel,
          paste: material.pasteButtonLabel,
          selectAll: material.selectAllButtonLabel,
          editColor: l10n.skinStudioEditColor,
          rename: l10n.skinStudioRenameSymbol,
          goToDefinition: l10n.skinStudioGoToDefinition,
          findReferences: l10n.skinStudioFindReferences,
        ),
        assist: _assist(),
        swatches: _swatches,
        onTapSwatch: _editColor,
        wrap: widget.wrap,
        ruler: 80,
        typing: MakiTyping(pairs: widget.isScript),
        onChanged: widget.onChanged,
        onCaret: widget.onCaret,
        breakpoints: widget.breakpoints,
        onToggleBreakpoint: widget.onToggleBreakpoint,
        currentLine: widget.currentLine,
        problemPlaces: [
          for (final d in widget.problems)
            if (d.line != null && d.column != null) (d.line!, d.column!),
        ],
        warningLines: {
          for (final d in widget.problems)
            if (d.severity == MakiSeverity.warning) ?d.line,
        },
        bindings: {
          const SingleActivator(
            LogicalKeyboardKey.keyF,
            shift: true,
            alt: true,
          ): () =>
              widget.onFormat?.call(),
          for (final meta in const [false, true]) ...{
            SingleActivator(
              LogicalKeyboardKey.keyS,
              control: !meta,
              meta: meta,
            ): () =>
                widget.onSave?.call(),
            SingleActivator(
              LogicalKeyboardKey.keyB,
              control: !meta,
              meta: meta,
            ): () =>
                widget.onCompile?.call(),
            SingleActivator(
              LogicalKeyboardKey.keyB,
              control: !meta,
              meta: meta,
              shift: true,
            ): () =>
                widget.onCompile?.call(),
          },
        },
      ),
    );
  }
}
