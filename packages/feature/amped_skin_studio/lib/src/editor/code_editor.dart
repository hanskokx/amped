import "dart:async";
import "dart:math";

import "package:amped_code_editor/amped_code_editor.dart";
import "package:amped_maki/amped_maki_core.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "../panels/file_dialogs.dart";
import "edits.dart";
import "find_bar.dart";
import "folding.dart";
import "line_bar.dart";
import "maki_code_controller.dart";
import "minimap.dart";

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
    this.reveal,
    this.onSave,
    this.onCompile,
    this.onFormat,
    this.breakpoints = const {},
    this.onToggleBreakpoint,
    this.currentLine,
    this.onGoTo,
    this.onFindReferences,
    this.renameable,
    this.onRename,
    this.describe,
    this.request,
    this.xml,
    this.onCaret,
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

  /// Says the uses of the name at an offset were asked for.
  final ValueChanged<int>? onFindReferences;

  /// The name at an offset that can be renamed, and how it is.
  final String? Function(int offset)? renameable;
  final void Function(int offset, String to)? onRename;

  /// What a member of a class of the language is for, said with its
  /// parameters.
  final String? Function(String className, String member)? describe;

  /// A command to run; a new request runs it again.
  final EditorRequest? request;

  /// What completes at an offset of the text, for a skin's XML: the text is
  /// then colored as XML. Null for any other text.
  final SkinXmlSuggestions Function(String text, int offset)? xml;

  /// Told where the caret is after it moves.
  final ValueChanged<int>? onCaret;

  @override
  State<MakiCodeEditor> createState() => _MakiCodeEditorState();
}

class _MakiCodeEditorState extends State<MakiCodeEditor> {
  late final MakiCodeController _controller = MakiCodeController(
    text: widget.text,
  );
  late final CodeCarets _carets = CodeCarets(
    _controller,
    comments: () => _controller.language.comments,
  );
  final FocusNode _focus = FocusNode();
  final ScrollController _vertical = ScrollController();
  final ScrollController _horizontal = ScrollController();

  List<MakiCompletion> _completions = const [];
  int _selected = 0;
  // Where the word being completed starts.
  int _wordStart = 0;

  final TextEditingController _query = TextEditingController();
  final TextEditingController _replacement = TextEditingController();
  final FocusNode _queryFocus = FocusNode();
  bool _finding = false;
  bool _matchCase = false;
  List<TextRange> _found = const [];
  int _current = -1;

  // What is said about the name pointed at, and where to show it.
  (String, Offset)? _hover;
  TextStyle _style = const TextStyle();

  bool _asking = false;

  // The folded blocks, by the line, from 0, that stays in sight.
  final Set<int> _folds = {};
  Map<int, int> _regions = const {};

  // The call the caret is in, while its parameters are being shown.
  MakiSignature? _signature;
  int _caret = -1;

  @override
  void initState() {
    super.initState();
    _controller.problems = widget.problems;
    _controller.highlight = widget.isScript;
    _controller.xml = widget.xml != null;
    _controller.addListener(_changed);
    _lastText = _controller.text;
    _refold();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reveal();
      _obey();
    });
  }

  void _obey() {
    final request = widget.request;
    if (request == null || request.taken || request.path != widget.path) return;
    request.taken = true;
    _focus.requestFocus();
    switch (request.command) {
      case EditorCommand.find:
        _openFind();
      case EditorCommand.goToDefinition:
        _goToDefinition();
      case EditorCommand.findReferences:
        _findReferences();
      case EditorCommand.parameterHints:
        _hint();
      case EditorCommand.toggleComment:
        _carets.command(
          (v) => toggleComment(v, _controller.language.comments),
        );
      case EditorCommand.goToLine:
        _askLine();
      case EditorCommand.renameSymbol:
        unawaited(_rename());
    }
  }

  // Shows the parameters of the call the caret is in, if it is in one.
  void _hint() {
    final offset = _controller.selection.baseOffset;
    final found = offset < 0 || !widget.isScript
        ? null
        : widget.service()?.signatureAt(widget.path, offset);
    if (found != null || _signature != null) {
      setState(() => _signature = found);
    }
  }

  void _findReferences() {
    final offset = _controller.selection.baseOffset;
    if (offset >= 0 && widget.isScript) widget.onFindReferences?.call(offset);
  }

  void _reveal() {
    final reveal = widget.reveal;
    if (reveal == null || reveal.taken || reveal.path != widget.path) return;
    final at = _controller.offsetOf(reveal.line, reveal.column);
    if (at == null) return;
    reveal.taken = true;
    _controller.selection = TextSelection.collapsed(offset: at);
    _focus.requestFocus();
    _scrollTo(at);
  }

  int _lineOf(int offset) => "\n"
      .allMatches(
        _controller.text.substring(0, min(offset, _controller.text.length)),
      )
      .length;

  // Whether the line, from 0, is inside a folded block.
  bool _isHidden(int line) => _folds.any(
    (start) => line > start && line <= (_regions[start] ?? start),
  );

  // How many lines in sight are above the line.
  int _rowOf(int line) {
    var row = line;
    for (var i = 0; i < line; i++) {
      if (_isHidden(i)) row--;
    }
    return row;
  }

  // Keeps the folds that are still blocks, and hides what they hide.
  void _refold() {
    _regions = foldRegions(_controller.text);
    _folds.removeWhere((start) => !_regions.containsKey(start));
    if (_folds.isEmpty) return _controller.showFolded(const []);
    final starts = [0];
    for (var i = 0; i < _controller.text.length; i++) {
      if (_controller.text[i] == "\n") starts.add(i + 1);
    }
    _controller.showFolded([
      for (final start in _folds.toList()..sort())
        TextRange(
          start: starts[start + 1],
          end: _regions[start]! + 1 < starts.length
              ? starts[_regions[start]! + 1]
              : _controller.text.length,
        ),
    ]);
  }

  void _fold(int line, {required bool folded}) {
    if (!_regions.containsKey(line)) return;
    setState(() {
      folded ? _folds.add(line) : _folds.remove(line);
      _refold();
    });
    // A caret left in what is now hidden goes to the line that stays.
    final caret = _controller.selection.baseOffset;
    if (caret >= 0 && folded && _isHidden(_lineOf(caret))) {
      final at = _controller.offsetOf(line + 1, 1) ?? 0;
      final end = _controller.text.indexOf("\n", at);
      _controller.selection = TextSelection.collapsed(
        offset: end < 0 ? _controller.text.length : end,
      );
    }
  }

  // The nearest block around the caret.
  void _foldHere({required bool folded}) {
    final caret = _controller.selection.baseOffset;
    if (caret < 0) return;
    final line = _lineOf(caret);
    for (var start = line; start >= 0; start--) {
      if ((_regions[start] ?? -1) >= line && _folds.contains(start) != folded) {
        return _fold(start, folded: folded);
      }
    }
  }

  // Opens whatever hides the line.
  void _show(int line) {
    if (!_isHidden(line)) return;
    setState(() {
      _folds.removeWhere(
        (start) => line > start && line <= (_regions[start] ?? start),
      );
      _refold();
    });
  }

  void _askLine() => setState(() => _asking = true);

  void _closeLine() {
    setState(() => _asking = false);
    _focus.requestFocus();
  }

  void _goToLine(int line) {
    final lines = "\n".allMatches(_controller.text).length + 1;
    final at = _controller.offsetOf(line.clamp(1, lines), 1) ?? 0;
    _closeLine();
    _controller.selection = TextSelection.collapsed(offset: at);
    _scrollTo(at);
  }

  // Brings the line of [offset] into the middle when it is out of sight.
  void _scrollTo(int offset) {
    if (!_vertical.hasClients) return;
    final line = _lineOf(offset);
    _show(line);
    final height = _lineHeight;
    final top = _rowOf(line) * height;
    final view = _vertical.position;
    if (top >= view.pixels &&
        top + height <= view.pixels + view.viewportDimension) {
      return;
    }
    _vertical.jumpTo(
      (top - view.viewportDimension / 2).clamp(0, view.maxScrollExtent),
    );
  }

  double get _lineHeight => (TextPainter(
    text: TextSpan(text: "1", style: _style),
    textDirection: TextDirection.ltr,
  )..layout()).preferredLineHeight;

  @override
  void didUpdateWidget(MakiCodeEditor old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      _controller.value = TextEditingValue(text: widget.text);
      _completions = const [];
      _folds.clear();
      _asking = false;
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
    _controller.problems = widget.problems;
    _controller.highlight = widget.isScript;
    _controller.xml = widget.xml != null;
    if (!identical(widget.reveal, old.reveal)) _reveal();
    if (!identical(widget.request, old.request)) {
      // The editor is told while it is being rebuilt, so it acts after.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _obey();
      });
    }
  }

  String _lastText = "";

  int _told = -1;

  void _changed() {
    final caret = _controller.selection.baseOffset;
    if (widget.onCaret != null && caret >= 0 && caret != _told) {
      _told = caret;
      // The caret also moves while the editor is being rebuilt.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCaret?.call(caret);
      });
    }
    if (_controller.text == _lastText) {
      // The caret moved into a folded block: it opens.
      if (_folds.isNotEmpty && caret >= 0) _show(_lineOf(caret));
      // The hint follows the caret, and goes when it leaves the call.
      if (_signature != null && caret != _caret) {
        _caret = caret;
        _hint();
      }
      return;
    }
    _caret = caret;
    final typed = _lastText.length < _controller.text.length;
    if (_folds.isNotEmpty) {
      // Blocks under an edit move with the lines it added or took.
      final by =
          "\n".allMatches(_controller.text).length -
          "\n".allMatches(_lastText).length;
      final line = caret < 0 ? 0 : _lineOf(caret);
      final moved = {
        for (final f in _folds) f + (f >= line - max(by, 0) ? by : 0),
      };
      _folds
        ..clear()
        ..addAll(moved);
    }
    _lastText = _controller.text;
    _refold();
    _hover = null;
    if (_finding) _search();
    widget.onChanged(_controller.text);
    final last = caret > 0 ? _controller.text[caret - 1] : "";
    if (_signature != null || (typed && (last == "(" || last == ","))) {
      _hint();
    }
    if (typed) {
      _complete(force: false);
    } else {
      _hide();
    }
  }

  void _hide() {
    if (_completions.isEmpty) return;
    setState(() => _completions = const []);
  }

  void _complete({required bool force}) {
    final offset = _controller.selection.baseOffset;
    if (offset < 0) return;
    if (_carets.several) return _hide();
    final text = _controller.text;
    final xml = widget.xml;
    if (xml != null) return _completeXml(xml(text, offset), offset, force);
    var start = offset;
    while (start > 0 && RegExp("[A-Za-z_0-9]").hasMatch(text[start - 1])) {
      start--;
    }
    final afterDot = start > 0 && text[start - 1] == ".";
    // Offered as the person types a name or after a dot; by hand anywhere.
    if (!widget.isScript || (!force && start == offset && !afterDot)) {
      return _hide();
    }
    final found =
        widget.service()?.completionsAt(widget.path, offset) ?? const [];
    // The one name already typed in full is nothing to offer.
    final list = [
      for (final c in found)
        if (c.label != text.substring(start, offset)) c,
    ];
    setState(() {
      _completions = list.take(200).toList();
      _selected = 0;
      _wordStart = start;
    });
  }

  // Offered as a name is typed, after `<` and inside new quotes; by hand
  // anywhere.
  void _completeXml(SkinXmlSuggestions found, int offset, bool force) {
    final text = _controller.text;
    final last = offset > 0 ? text[offset - 1] : "";
    if (!force && found.start == offset && last != "<" && last != '"') {
      return _hide();
    }
    final typed = text.substring(found.start.clamp(0, offset), offset);
    setState(() {
      _completions = [
        for (final c in found.completions)
          if (c.label != typed) _XmlCompletion(c),
      ];
      _selected = 0;
      _wordStart = found.start;
    });
  }

  void _accept(MakiCompletion completion) {
    final offset = _controller.selection.baseOffset;
    final text = _controller.text;
    final updated =
        text.substring(0, _wordStart) +
        completion.insertText +
        text.substring(offset);
    final back = completion is _XmlCompletion ? completion.caretBack : 0;
    final at = _wordStart + completion.insertText.length - back;
    _controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: at),
    );
    _hide();
    // Between the quotes of a new attribute, its values are offered.
    if (back > 0) _complete(force: false);
  }

  // Changes the text the way a command does, as if typed.
  void _edit(TextEditingValue Function(TextEditingValue) command) {
    _controller.value = command(_controller.value);
    _hide();
  }

  void _openFind() {
    final selection = _controller.selection;
    if (selection.isValid && !selection.isCollapsed) {
      final picked = selection.textInside(_controller.text);
      if (!picked.contains("\n")) _query.text = picked;
    }
    setState(() {
      _finding = true;
      _search();
    });
    _queryFocus.requestFocus();
    _query.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _query.text.length,
    );
  }

  void _closeFind() {
    setState(() => _finding = false);
    _controller.showFound(const [], -1);
    _focus.requestFocus();
  }

  // Finds the matches, standing on the first at or after the caret.
  void _search() {
    _found = findAll(_controller.text, _query.text, matchCase: _matchCase);
    final caret = _controller.selection.start;
    final next = _found.indexWhere((m) => m.start >= caret);
    _current = _found.isEmpty ? -1 : (next < 0 ? 0 : next);
    _controller.showFound(_found, _current);
  }

  void _select(int index) {
    final match = _found[index];
    setState(() => _current = index);
    _controller.selection = TextSelection(
      baseOffset: match.start,
      extentOffset: match.end,
    );
    _controller.showFound(_found, index);
    _scrollTo(match.start);
  }

  void _step(int by) {
    if (_found.isEmpty) return;
    final here = _found[_current];
    final selection = _controller.selection;
    // The match stood on is gone to before the one after it.
    final onIt = selection.start == here.start && selection.end == here.end;
    _select(onIt ? (_current + by) % _found.length : _current);
  }

  void _replace() {
    if (_current < 0) return;
    final match = _found[_current];
    final selection = _controller.selection;
    if (selection.start != match.start || selection.end != match.end) {
      return _select(_current);
    }
    final by = _replacement.text;
    _controller.value = TextEditingValue(
      text: _controller.text.replaceRange(match.start, match.end, by),
      selection: TextSelection.collapsed(offset: match.start + by.length),
    );
    _hide();
    setState(_search);
    if (_current >= 0) _select(_current);
  }

  void _replaceAll() {
    if (_found.isEmpty) return;
    var text = _controller.text;
    for (final match in _found.reversed) {
      text = text.replaceRange(match.start, match.end, _replacement.text);
    }
    _controller.value = TextEditingValue(
      text: text,
      selection: const TextSelection.collapsed(offset: 0),
    );
    _hide();
    setState(_search);
  }

  // Asks for a new name for what is at the caret.
  Future<void> _rename() async {
    final offset = _controller.selection.baseOffset;
    if (offset < 0 || !widget.isScript) return;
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

  void _goToDefinition() {
    final offset = _controller.selection.baseOffset;
    if (offset < 0 || !widget.isScript) return;
    final at = widget.service()?.definitionAt(widget.path, offset);
    if (at == null) return;
    widget.onGoTo?.call(at.path, at.line, at.column);
  }

  // What is said about the name under the pointer, at [local] in the text.
  void _point(Offset local) {
    if (!widget.isScript) return;
    final seen = local.dy ~/ _lineHeight;
    final lines = _controller.text.split("\n");
    var row = seen;
    for (var i = 0; i <= row && i < lines.length; i++) {
      if (_isHidden(i)) row++;
    }
    String? said;
    if (row >= 0 && row < lines.length) {
      final painter = TextPainter(
        text: TextSpan(text: lines[row], style: _style),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = local.dx - 8;
      if (x >= 0 && x <= painter.width) {
        var offset = painter.getPositionForOffset(Offset(x, 0)).offset;
        for (var i = 0; i < row; i++) {
          offset += lines[i].length + 1;
        }
        said = widget.service()?.hoverAt(widget.path, offset)?.text;
      }
    }
    if (said == null) return _unpoint();
    if (said == _hover?.$1) return;
    setState(
      () => _hover = (said!, Offset(local.dx, (seen + 1) * _lineHeight)),
    );
  }

  void _unpoint() {
    if (_hover != null) setState(() => _hover = null);
  }

  // Whether Ctrl or Cmd+K was just pressed: the next key finishes the chord.
  bool _chording = false;

  // Ctrl or Cmd+K, then 0 folds every block and J opens them.
  bool _chord(LogicalKeyboardKey key) {
    final keys = HardwareKeyboard.instance;
    final command = keys.isControlPressed || keys.isMetaPressed;
    if (command && !keys.isShiftPressed && key == LogicalKeyboardKey.keyK) {
      return _chording = true;
    }
    if (!_chording) return false;
    final fold = key == LogicalKeyboardKey.digit0;
    if (!fold && key != LogicalKeyboardKey.keyJ) {
      // A modifier on the way to the second key leaves the chord waiting.
      if (key.synonyms.isEmpty) _chording = false;
      return false;
    }
    _chording = false;
    setState(() {
      _folds.clear();
      if (fold) _folds.addAll(_regions.keys);
      _refold();
    });
    return true;
  }

  // The next problem after the caret, or the one before it.
  void _problem({required bool back}) {
    final places = [
      for (final d in widget.problems)
        if (d.line != null && d.column != null)
          ?_controller.offsetOf(d.line!, d.column!),
    ]..sort();
    if (places.isEmpty) return;
    final caret = _controller.selection.baseOffset;
    final at = back
        ? places.lastWhere((p) => p < caret, orElse: () => places.last)
        : places.firstWhere((p) => p > caret, orElse: () => places.first);
    _controller.selection = TextSelection.collapsed(offset: at);
    _scrollTo(at);
  }

  // The next match, opening the find bar when it is shut.
  void _findAgain({required bool back}) {
    if (!_finding) return _openFind();
    _step(back ? -1 : 1);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (_chord(key)) return KeyEventResult.handled;
    // The list of suggestions has the arrows, Enter and Tab while it is open.
    if ((_completions.isEmpty || _carets.several) && _carets.handleKey(event)) {
      _hide();
      final caret = _controller.selection.baseOffset;
      if (caret >= 0) _scrollTo(caret);
      return KeyEventResult.handled;
    }
    if (_completions.isEmpty) {
      if (key == LogicalKeyboardKey.tab) {
        _edit(HardwareKeyboard.instance.isShiftPressed ? outdent : indent);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.escape && _signature != null) {
        setState(() => _signature = null);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.escape && _finding) {
        _closeFind();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      setState(() => _selected = (_selected + 1) % _completions.length);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      setState(
        () => _selected =
            (_selected - 1 + _completions.length) % _completions.length,
      );
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.tab) {
      _accept(_completions[_selected]);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      _hide();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _carets.dispose();
    _controller.dispose();
    _query.dispose();
    _replacement.dispose();
    _queryFocus.dispose();
    _focus.dispose();
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final style = TextStyle(
      fontFamily: "monospace",
      fontFamilyFallback: const ["Menlo", "Consolas", "Courier New"],
      fontSize: 13,
      height: 1.4,
      color: theme.colorScheme.onSurface,
    );
    _style = style;
    final lines = max(1, "\n".allMatches(_controller.text).length + 1);
    final longest = _controller.text
        .split("\n")
        .fold<int>(0, (m, l) => max(m, l.length));
    final charWidth =
        (TextPainter(
          text: TextSpan(text: "M" * 10, style: style),
          textDirection: TextDirection.ltr,
        )..layout()).width /
        10;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () =>
            widget.onSave?.call(),
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): () =>
            widget.onSave?.call(),
        const SingleActivator(LogicalKeyboardKey.keyB, control: true): () =>
            widget.onCompile?.call(),
        const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () =>
            widget.onCompile?.call(),
        const SingleActivator(
          LogicalKeyboardKey.keyF,
          shift: true,
          alt: true,
        ): () =>
            widget.onFormat?.call(),
        const SingleActivator(LogicalKeyboardKey.space, control: true): () =>
            _complete(force: true),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _openFind,
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): _openFind,
        // Go to line is Ctrl+G everywhere; Cmd+G finds the next match.
        const SingleActivator(LogicalKeyboardKey.keyG, control: true): _askLine,
        const SingleActivator(LogicalKeyboardKey.keyG, meta: true): () =>
            _findAgain(back: false),
        const SingleActivator(LogicalKeyboardKey.f3): () =>
            _findAgain(back: false),
        const SingleActivator(LogicalKeyboardKey.f3, shift: true): () =>
            _findAgain(back: true),
        const SingleActivator(LogicalKeyboardKey.f8): () =>
            _problem(back: false),
        const SingleActivator(LogicalKeyboardKey.f8, shift: true): () =>
            _problem(back: true),
        const SingleActivator(LogicalKeyboardKey.keyH, control: true):
            _openFind,
        const SingleActivator(
          LogicalKeyboardKey.keyF,
          meta: true,
          alt: true,
        ): _openFind,
        for (final meta in const [false, true]) ...{
          SingleActivator(
            LogicalKeyboardKey.keyB,
            control: !meta,
            meta: meta,
            shift: true,
          ): () =>
              widget.onCompile?.call(),
          SingleActivator(
            LogicalKeyboardKey.bracketLeft,
            control: !meta,
            meta: meta,
            alt: true,
          ): () =>
              _foldHere(folded: true),
          SingleActivator(
            LogicalKeyboardKey.bracketRight,
            control: !meta,
            meta: meta,
            alt: true,
          ): () =>
              _foldHere(folded: false),
        },
        const SingleActivator(LogicalKeyboardKey.f2): () =>
            unawaited(_rename()),
        const SingleActivator(LogicalKeyboardKey.f12): _goToDefinition,
        const SingleActivator(LogicalKeyboardKey.f12, shift: true):
            _findReferences,
        const SingleActivator(
          LogicalKeyboardKey.space,
          control: true,
          shift: true,
        ): _hint,
      },
      child: Semantics(
        label: l10n.skinStudioEditor,
        child: Column(
          children: [
            if (_finding)
              FindBar(
                query: _query,
                replacement: _replacement,
                focus: _queryFocus,
                matchCase: _matchCase,
                current: _current + 1,
                count: _found.length,
                onChanged: () => setState(_search),
                onMatchCase: () => setState(() {
                  _matchCase = !_matchCase;
                  _search();
                }),
                onStep: _step,
                onReplace: _replace,
                onReplaceAll: _replaceAll,
                onClose: _closeFind,
              ),
            if (_asking) LineBar(onGo: _goToLine, onClose: _closeLine),
            Expanded(
              child: ColoredBox(
                color: AmpedColors.code,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // As many lines as fill the pane, so that a click
                    // anywhere in it is a click in the text.
                    final rows = (constraints.maxHeight / _lineHeight).floor();
                    // The text in small, where there is room for it beside
                    // the script and more of it than fits.
                    final mapped =
                        constraints.maxWidth > 560 && lines > max(1, rows);
                    final width = max(
                      constraints.maxWidth - 62 - (mapped ? Minimap.width : 0),
                      longest * charWidth + 48,
                    );
                    final scrolled = Scrollbar(
                      controller: _vertical,
                      child: SingleChildScrollView(
                        controller: _vertical,
                        child: SingleChildScrollView(
                          controller: _horizontal,
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _Gutter(
                                lines: [
                                  for (var i = 0; i < lines; i++)
                                    if (!_isHidden(i)) i,
                                ],
                                regions: _regions,
                                folded: _folds,
                                onFold: (line) => _fold(
                                  line,
                                  folded: !_folds.contains(line),
                                ),
                                style: style,
                                breakpoints: widget.breakpoints,
                                currentLine: widget.currentLine,
                                onTap: widget.onToggleBreakpoint,
                              ),
                              SizedBox(
                                width: width,
                                child: Focus(
                                  onKeyEvent: _key,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      ListenableBuilder(
                                        listenable: _controller,
                                        builder: (context, _) => _CaretLine(
                                          text: _controller.value,
                                          height: _lineHeight,
                                          rowOf: _rowOf,
                                        ),
                                      ),
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: CustomPaint(
                                            key: const ValueKey("indentGuides"),
                                            painter: _IndentGuides(
                                              levels: [
                                                for (final (i, level)
                                                    in indentLevels(
                                                      _controller.text,
                                                    ).indexed)
                                                  if (!_isHidden(i)) level,
                                              ],
                                              step: charWidth * 2,
                                              height: _lineHeight,
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.1),
                                            ),
                                          ),
                                        ),
                                      ),
                                      CodeCaretLayer(
                                        carets: _carets,
                                        focusNode: _focus,
                                        color: theme.colorScheme.primary,
                                        child: MouseRegion(
                                          onHover: (e) =>
                                              _point(e.localPosition),
                                          onExit: (_) => _unpoint(),
                                          child: TextField(
                                            controller: _controller,
                                            focusNode: _focus,
                                            minLines: max(1, rows),
                                            maxLines: null,
                                            style: style,
                                            // Every line is held to one height,
                                            // except while some are folded: then
                                            // the floor under them is next to
                                            // nothing, for those to take no room.
                                            strutStyle: _folds.isEmpty
                                                ? null
                                                : const StrutStyle(
                                                    fontSize: 0.001,
                                                    height: 0.001,
                                                    leading: 0,
                                                  ),
                                            cursorColor:
                                                theme.colorScheme.primary,
                                            inputFormatters: [
                                              _carets.formatter(
                                                MakiTyping(
                                                  pairs: widget.isScript,
                                                ),
                                              ),
                                            ],
                                            onTap: () {
                                              final keys =
                                                  HardwareKeyboard.instance;
                                              if (keys.isControlPressed ||
                                                  keys.isMetaPressed) {
                                                _goToDefinition();
                                              }
                                            },
                                            keyboardType:
                                                TextInputType.multiline,
                                            autocorrect: false,
                                            enableSuggestions: false,
                                            decoration: const InputDecoration(
                                              isCollapsed: true,
                                              filled: false,
                                              border: InputBorder.none,
                                              enabledBorder: InputBorder.none,
                                              focusedBorder: InputBorder.none,
                                              contentPadding:
                                                  EdgeInsets.fromLTRB(
                                                    8,
                                                    0,
                                                    8,
                                                    0,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (_hover != null)
                                        Positioned(
                                          left: _hover!.$2.dx,
                                          top: _hover!.$2.dy,
                                          child: _HoverCard(text: _hover!.$1),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                    if (!mapped) return scrolled;
                    return Row(
                      children: [
                        Expanded(child: scrolled),
                        Minimap(
                          lines: _controller.text.split("\n"),
                          scroll: _vertical,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
            if (_signature case final signature?)
              _SignatureHint(
                signature: signature,
                description: switch ((signature.className, signature.member)) {
                  (final name?, final member?) => widget.describe?.call(
                    name,
                    member,
                  ),
                  _ => null,
                },
              ),
            if (_completions.isNotEmpty)
              _Suggestions(
                completions: _completions,
                selected: _selected,
                onPick: _accept,
              ),
          ],
        ),
      ),
    );
  }
}

/// A suggestion for XML, in the editor's list.
class _XmlCompletion extends MakiCompletion {
  _XmlCompletion(SkinXmlCompletion from)
    : caretBack = from.caretBack,
      super(
        from.label,
        switch (from.kind) {
          SkinXmlCompletionKind.element ||
          SkinXmlCompletionKind.closingTag => MakiCompletionKind.className,
          SkinXmlCompletionKind.attribute => MakiCompletionKind.member,
          SkinXmlCompletionKind.value => MakiCompletionKind.variable,
        },
        insertText: from.insertText,
      );

  /// How far before the end of the inserted text the caret goes.
  final int caretBack;
}

/// The line numbers, with the breakpoints, the line a script is stopped at and
/// the arrows that fold blocks.
class _Gutter extends StatelessWidget {
  const _Gutter({
    required this.lines,
    required this.regions,
    required this.folded,
    required this.onFold,
    required this.style,
    required this.breakpoints,
    required this.currentLine,
    required this.onTap,
  });

  /// The lines in sight, from 0.
  final List<int> lines;
  final Map<int, int> regions;
  final Set<int> folded;
  final ValueChanged<int> onFold;
  final TextStyle style;
  final Set<int> breakpoints;
  final int? currentLine;
  final ValueChanged<int>? onTap;

  static const double _width = 54;
  static const double _arrows = 16;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = SkinStudioLocalizations.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.4);
    final height = (TextPainter(
      text: TextSpan(text: "1", style: style),
      textDirection: TextDirection.ltr,
    )..layout()).preferredLineHeight;
    final rows = {for (final (row, line) in lines.indexed) line: row};
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (tap) {
        final row = (tap.localPosition.dy / height).floor();
        if (row < 0 || row >= lines.length) return;
        final line = lines[row];
        if (tap.localPosition.dx >= _width - _arrows &&
            regions.containsKey(line)) {
          onFold(line);
        } else {
          onTap?.call(line + 1);
        }
      },
      child: SizedBox(
        width: _width,
        child: Stack(
          children: [
            if (rows[(currentLine ?? 0) - 1] case final row?)
              Positioned(
                top: row * height,
                left: 0,
                right: 0,
                height: height,
                child: ColoredBox(
                  color: theme.colorScheme.tertiary.withValues(alpha: 0.35),
                ),
              ),
            for (final line in breakpoints)
              if (rows[line - 1] case final row?)
                Positioned(
                  top: row * height + (height - 8) / 2,
                  left: 4,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.error,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            for (final line in regions.keys)
              if (rows[line] case final row?)
                Positioned(
                  top: row * height,
                  right: 0,
                  width: _arrows,
                  height: height,
                  child: Icon(
                    folded.contains(line)
                        ? Icons.chevron_right
                        : Icons.expand_more,
                    key: ValueKey(("fold", line + 1)),
                    semanticLabel: folded.contains(line)
                        ? l10n.skinStudioUnfold
                        : l10n.skinStudioFold,
                    size: 14,
                    color: muted,
                  ),
                ),
            Padding(
              padding: const EdgeInsets.only(right: _arrows),
              child: Align(
                alignment: Alignment.topRight,
                child: Text(
                  [for (final line in lines) "${line + 1}"].join("\n"),
                  textAlign: TextAlign.right,
                  style: style.copyWith(color: muted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A faint line down each step of indentation.
class _IndentGuides extends CustomPainter {
  const _IndentGuides({
    required this.levels,
    required this.step,
    required this.height,
    required this.color,
  });

  /// How deep each line in sight is.
  final List<int> levels;
  final double step;
  final double height;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final (row, level) in levels.indexed) {
      for (var i = 0; i < level; i++) {
        canvas.drawRect(
          Rect.fromLTWH(8 + i * step, row * height, 1, height),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_IndentGuides old) =>
      !listEquals(old.levels, levels) ||
      old.step != step ||
      old.height != height ||
      old.color != color;
}

/// A faint band behind the line the caret is on.
class _CaretLine extends StatelessWidget {
  const _CaretLine({
    required this.text,
    required this.height,
    required this.rowOf,
  });

  final TextEditingValue text;
  final double height;
  final int Function(int line) rowOf;

  @override
  Widget build(BuildContext context) {
    final at = text.selection.baseOffset;
    if (at < 0 || !text.selection.isCollapsed) return const SizedBox.shrink();
    final line = "\n"
        .allMatches(text.text.substring(0, min(at, text.text.length)))
        .length;
    return Positioned(
      top: rowOf(line) * height,
      left: 0,
      right: 0,
      height: height,
      child: ColoredBox(
        key: const ValueKey("caretLine"),
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06),
      ),
    );
  }
}

/// What the language service says about the name pointed at.
class _HoverCard extends StatelessWidget {
  const _HoverCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IgnorePointer(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          border: Border.all(color: theme.dividerColor),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(text, style: theme.textTheme.bodySmall),
      ),
    );
  }
}

/// The parameters of the call being written, the one the caret is at in
/// bold, with what the call is for.
class _SignatureHint extends StatelessWidget {
  const _SignatureHint({required this.signature, required this.description});

  final MakiSignature signature;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = signature.label;
    final parameters = signature.parameters;
    // Where the parameter at the caret is written in the label.
    var start = -1;
    var from = label.indexOf("(") + 1;
    for (var i = 0; i < parameters.length && i <= signature.active; i++) {
      start = label.indexOf(parameters[i], from);
      if (start < 0) break;
      from = start + parameters[i].length;
    }
    final marked = signature.active < parameters.length && start >= 0;
    final description = this.description;
    return Semantics(
      label: SkinStudioLocalizations.of(context).skinStudioParameterHints,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          border: Border(top: BorderSide(color: theme.dividerColor)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  if (!marked)
                    TextSpan(text: label)
                  else ...[
                    TextSpan(text: label.substring(0, start)),
                    TextSpan(
                      text: parameters[signature.active],
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    TextSpan(
                      text: label.substring(
                        start + parameters[signature.active].length,
                      ),
                    ),
                  ],
                ],
              ),
              style: theme.textTheme.bodySmall,
            ),
            if (description != null)
              Text(description, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// The list of completions under the editor.
class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.completions,
    required this.selected,
    required this.onPick,
  });

  final List<MakiCompletion> completions;
  final int selected;
  final ValueChanged<MakiCompletion> onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = SkinStudioLocalizations.of(context);
    return Semantics(
      label: l10n.skinStudioSuggestions,
      child: Container(
        constraints: const BoxConstraints(maxHeight: 160),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest,
          border: Border(top: BorderSide(color: theme.dividerColor)),
        ),
        child: ListView.builder(
          itemCount: completions.length,
          itemExtent: 24,
          itemBuilder: (context, i) => InkWell(
            onTap: () => onPick(completions[i]),
            child: Container(
              color: i == selected
                  ? theme.colorScheme.primary.withValues(alpha: 0.18)
                  : null,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  Text(
                    completions[i].label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      completions[i].detail,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
