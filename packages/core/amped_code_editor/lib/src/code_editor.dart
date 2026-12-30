import "dart:async";
import "dart:math";

import "package:amped_shared_ui/design.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "assist.dart";
import "caret_layer.dart";
import "carets.dart";
import "code_controller.dart";
import "commands.dart";
import "find_bar.dart";
import "folding.dart";
import "gutter.dart";
import "line_bar.dart";
import "minimap.dart";
import "popups.dart";
import "strings.dart";
import "text_search.dart";

/// The size of the code and the height of its lines: larger where the screen
/// is touched, as a phone zooms in on small text.
({double size, double line}) codeMetrics() {
  final touch =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  return touch ? (size: 16.0, line: 24.0) : (size: 13.0, line: 20.0);
}

const double _padTop = 6;
const double _padBottom = 40;
const double _padSide = 8;

/// The editor of the studios: line numbers, colors, folding, find and replace,
/// completion and the keys of Visual Studio Code.
///
/// The text is [controller]'s; what a language knows about it comes from
/// [assist].
class CodeEditor extends StatefulWidget {
  const CodeEditor({
    required this.controller,
    required this.strings,
    this.documentKey,
    this.assist = const CodeAssist(),
    this.focusNode,
    this.undoController,
    this.onChanged,
    this.onCaret,
    this.typing,
    this.onTab,
    this.onNewLine,
    this.bindings = const {},
    this.wrap = false,
    this.ruler,
    this.breakpoints = const {},
    this.onToggleBreakpoint,
    this.currentLine,
    this.errorLine,
    this.problemPlaces = const [],
    this.warningLines = const {},
    this.swatches,
    this.onTapSwatch,
    super.key,
  });

  final CodeController controller;
  final CodeEditorStrings strings;

  /// Which document the text is: another one drops the folds and the lists.
  final Object? documentKey;
  final CodeAssist assist;
  final FocusNode? focusNode;
  final UndoHistoryController? undoController;
  final ValueChanged<String>? onChanged;

  /// Told where the caret is after it moves.
  final ValueChanged<int>? onCaret;

  /// What the language does to what is typed, such as closing a bracket.
  final TextInputFormatter? typing;

  /// What Tab does, [back] with Shift. Null indents and outdents the lines.
  final TextEditingValue Function(TextEditingValue value, {required bool back})?
  onTab;

  /// What Enter does, when the typing does not see to it.
  final TextEditingValue Function(TextEditingValue value)? onNewLine;

  /// Keys of the host's own, such as save.
  final Map<ShortcutActivator, VoidCallback> bindings;

  /// Whether long lines go on to the next row.
  final bool wrap;

  /// The column a faint line is drawn after, to write up to; null for none.
  final int? ruler;

  /// Lines, from 1.
  final Set<int> breakpoints;
  final ValueChanged<int>? onToggleBreakpoint;

  /// The line a script is stopped at.
  final int? currentLine;

  /// The line with an error, marked across the editor.
  final int? errorLine;

  /// Where the problems are, as lines and columns from 1, for F8.
  final List<(int, int)> problemPlaces;

  /// The lines of [problemPlaces], from 1, whose problem is only a warning.
  final Set<int> warningLines;

  /// The colors a text's lines set, by line, from 1, shown beside them.
  final Map<int, Color> Function(String text)? swatches;

  /// Says a line's swatch was tapped, and where it is on screen.
  final void Function(int line, Rect rect)? onTapSwatch;

  @override
  State<CodeEditor> createState() => CodeEditorState();
}

/// What a host can ask of its editor, through a [GlobalKey].
class CodeEditorState extends State<CodeEditor>
    implements TextSelectionGestureDetectorBuilderDelegate {
  @override
  final GlobalKey<EditableTextState> editableTextKey =
      GlobalKey<EditableTextState>();

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => true;

  late final _Gestures _gestures = _Gestures(this);

  late CodeCarets _carets = _caretsOf(widget.controller);

  CodeCarets _caretsOf(CodeController controller) =>
      CodeCarets(controller, comments: () => controller.language.comments);

  CodeController get _controller => widget.controller;

  FocusNode? _own;
  FocusNode get _focus => widget.focusNode ?? (_own ??= FocusNode());

  final ScrollController _vertical = ScrollController();
  final ScrollController _horizontal = ScrollController();

  List<CodeCompletion> _completions = const [];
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
  (CodeHover, Offset)? _hover;

  // Where the mouse is over the text, so a key can show the link under it.
  Offset? _pointer;
  final GlobalKey _stack = GlobalKey();

  bool _asking = false;

  // The folded blocks, by the line, from 0, that stays in sight.
  final Set<int> _folds = {};
  Map<int, int> _regions = const {};

  // The call the caret is in, while its parameters are being shown.
  CodeSignature? _signature;
  int _caret = -1;
  int _told = -1;
  String _lastText = "";

  /// Whether Escape was just pressed, so that Tab moves on.
  bool _leaving = false;

  // Whether Ctrl or Cmd+K was just pressed: the next key finishes the chord.
  bool _chording = false;

  CodeLayout _layout = CodeLayout(const [0]);
  double _lineHeight = 20;

  @override
  void initState() {
    super.initState();
    _attach();
    HardwareKeyboard.instance.addHandler(_modified);
    // The browser's own menu has nothing to edit in a canvas.
    if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
  }

  void _attach() {
    _controller.addListener(_changed);
    _lastText = _controller.text;
    _refold();
  }

  @override
  void didUpdateWidget(CodeEditor old) {
    super.didUpdateWidget(old);
    final other = old.documentKey != widget.documentKey;
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      _carets.dispose();
      _carets = _caretsOf(widget.controller);
    }
    if (other || old.controller != widget.controller) {
      _completions = const [];
      _signature = null;
      _asking = false;
      _folds.clear();
      if (old.controller != widget.controller) {
        _attach();
      } else {
        _lastText = _controller.text;
        _refold();
      }
    }
  }

  @override
  void dispose() {
    if (kIsWeb) unawaited(BrowserContextMenu.enableContextMenu());
    widget.controller.removeListener(_changed);
    HardwareKeyboard.instance.removeHandler(_modified);
    _carets.dispose();
    _query.dispose();
    _replacement.dispose();
    _queryFocus.dispose();
    _own?.dispose();
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  /// Gives the editor the keyboard.
  void focus() => _focus.requestFocus();

  /// Puts the caret at [offset] and brings it into sight.
  void goTo(int offset) {
    focus();
    _controller.selection = TextSelection.collapsed(offset: offset);
    _scrollTo(offset);
  }

  /// Opens the find bar, looking for what is selected.
  void openFind() {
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

  /// Asks which line to go to.
  void askLine() => setState(() => _asking = true);

  /// Copies or cuts as the editor's keys do, where that is not what a text
  /// field does; see [CodeCarets.copy].
  bool copySpecial({required bool cut}) => _carets.copy(cut: cut);

  /// Puts away every caret but one.
  void singleCaret() => _carets.clear();

  /// Comments or uncomments the lines.
  void toggleLineComment() => _carets.command(
    (v) => toggleComment(v, _controller.language.comments),
  );

  /// Shows the parameters of the call the caret is in, if it is in one.
  void showParameters() {
    final offset = _controller.selection.baseOffset;
    final found = offset < 0 ? null : widget.assist.signature?.call(offset);
    if (found != null || _signature != null) {
      setState(() => _signature = found);
    }
  }

  /// Asks where the name at the caret is declared.
  void goToDefinition() => _atCaret(widget.assist.goToDefinition);

  /// Asks for every use of the name at the caret.
  void findReferences() => _atCaret(widget.assist.findReferences);

  /// Offers what can be done with the name at the caret, in a menu there that
  /// takes the keys.
  Future<void> showNameActions() async {
    final editable = editableTextKey.currentState;
    final offset = _controller.selection.baseOffset;
    if (editable == null || offset < 0) return;
    final entries = nameActions(widget.assist, widget.strings, offset);
    if (entries.isEmpty) return;
    final render = editable.renderEditable;
    final caret = render.getLocalRectForCaret(TextPosition(offset: offset));
    final chosen = await showStudioMenu<VoidCallback>(
      context: context,
      at: render.localToGlobal(caret.bottomLeft),
      entries: entries,
      barrierLabel: widget.strings.editor,
    );
    if (mounted) chosen?.call();
  }

  /// Asks to rename what is at the caret.
  void renameSymbol() => _atCaret(widget.assist.rename);

  void _atCaret(void Function(int offset)? run) {
    final offset = _controller.selection.baseOffset;
    if (offset >= 0) run?.call(offset);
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
      final at = _controller.offsetAt(line + 1, 1) ?? 0;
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

  void _closeLine() {
    setState(() => _asking = false);
    focus();
  }

  void _goToLine(int line) {
    final lines = "\n".allMatches(_controller.text).length + 1;
    final at = _controller.offsetAt(line.clamp(1, lines), 1) ?? 0;
    _closeLine();
    goTo(at);
  }

  // Brings the line of [offset] into the middle when it is out of sight.
  void _scrollTo(int offset) {
    if (!_vertical.hasClients) return;
    final line = _lineOf(offset);
    _show(line);
    var top = _padTop + _layout.top(line);
    // A line that has only now opened is not laid out yet.
    if (line >= _layout.count) top = _padTop + line * _lineHeight;
    final view = _vertical.position;
    if (top >= view.pixels &&
        top + _lineHeight <= view.pixels + view.viewportDimension) {
      return;
    }
    _vertical.jumpTo(
      (top - view.viewportDimension / 3).clamp(0, view.maxScrollExtent),
    );
  }

  void _changed() {
    if (!mounted) return;
    final caret = _controller.selection.baseOffset;
    if (widget.onCaret != null && caret >= 0 && caret != _told) {
      _told = caret;
      // The caret also moves while the editor is being rebuilt.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCaret?.call(caret);
      });
    }
    setState(() {});
    if (_controller.text == _lastText) {
      // The caret moved into a folded block: it opens.
      if (_folds.isNotEmpty && caret >= 0) _show(_lineOf(caret));
      // The hint follows the caret, and goes when it leaves the call.
      if (_signature != null && caret != _caret) {
        _caret = caret;
        showParameters();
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
    widget.onChanged?.call(_controller.text);
    final last = caret > 0 ? _controller.text[caret - 1] : "";
    if (_signature != null || (typed && (last == "(" || last == ","))) {
      showParameters();
    }
    if (typed) {
      _complete(asked: false);
    } else {
      _hide();
    }
  }

  void _hide() {
    if (_completions.isEmpty) return;
    setState(() => _completions = const []);
  }

  void _complete({required bool asked}) {
    final offset = _controller.selection.baseOffset;
    if (offset < 0 || _carets.several) return _hide();
    final found = widget.assist.completions?.call(offset, asked: asked);
    if (found == null) return _hide();
    final typed = _controller.text.substring(
      found.start.clamp(0, offset),
      offset,
    );
    setState(() {
      // The one name already typed in full is nothing to offer.
      _completions = [
        for (final c in found.items)
          if (c.label != typed) c,
      ].take(200).toList();
      _selected = 0;
      _wordStart = found.start;
    });
  }

  void _accept(CodeCompletion completion) {
    final offset = _controller.selection.baseOffset;
    final text = _controller.text;
    final at = _wordStart + completion.insertText.length - completion.caretBack;
    _controller.value = TextEditingValue(
      text:
          text.substring(0, _wordStart) +
          completion.insertText +
          text.substring(offset),
      selection: TextSelection.collapsed(offset: at),
    );
    _hide();
    // Between the quotes of a new attribute, its values are offered.
    if (completion.caretBack > 0) _complete(asked: false);
  }

  // Changes the text the way a command does, as if typed.
  void _edit(TextEditingValue Function(TextEditingValue) command) {
    _controller.value = command(_controller.value);
    _hide();
  }

  void _closeFind() {
    setState(() => _finding = false);
    _controller.showFound(const [], -1);
    focus();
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

  // The next match, opening the find bar when it is shut.
  void _findAgain({required bool back}) {
    if (!_finding) return openFind();
    _step(back ? -1 : 1);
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

  // The offset of the text at [position], null past the end of a line.
  int? _offsetUnder(Offset position) {
    final editable = editableTextKey.currentState?.renderEditable;
    if (editable == null) return null;
    final offset = editable.getPositionForPoint(position).offset;
    final caret = editable.getLocalRectForCaret(TextPosition(offset: offset));
    final at = editable.globalToLocal(position);
    return (at.dx - caret.center.dx).abs() < _lineHeight ? offset : null;
  }

  // Underlines the link under the pointer while Ctrl or Cmd is held.
  void _showLink() {
    final keys = HardwareKeyboard.instance;
    final pointer = _pointer;
    final offset =
        pointer != null && (keys.isControlPressed || keys.isMetaPressed)
        ? _offsetUnder(pointer)
        : null;
    final link = offset == null ? null : widget.assist.linkAt?.call(offset);
    // A controller of another kind underlines nothing.
    if (widget.controller case final CodeController controller) {
      controller.link = link;
    }
  }

  // A key went down or up: only watched, never taken.
  bool _modified(KeyEvent event) {
    if (mounted) _showLink();
    return false;
  }

  // What is said about the name under the pointer.
  void _point(PointerHoverEvent event) {
    _pointer = event.position;
    _showLink();
    final hover = widget.assist.hover;
    final editable = editableTextKey.currentState?.renderEditable;
    final stack = _stack.currentContext?.findRenderObject() as RenderBox?;
    if (hover == null || editable == null || stack == null) return;
    final offset = editable.getPositionForPoint(event.position).offset;
    final caret = editable.getLocalRectForCaret(TextPosition(offset: offset));
    final at = editable.globalToLocal(event.position);
    // Past the end of a line is over no name.
    final near = (at.dx - caret.center.dx).abs() < _lineHeight;
    final said = near ? hover(offset) : null;
    if (said == null) return _unpoint();
    if (said == _hover?.$1) return;
    final under = stack.globalToLocal(
      editable.localToGlobal(caret.bottomLeft),
    );
    setState(() => _hover = (said, under));
  }

  void _leave() {
    _pointer = null;
    _showLink();
    _unpoint();
  }

  void _unpoint() {
    if (_hover != null) setState(() => _hover = null);
  }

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
      for (final (line, column) in widget.problemPlaces)
        ?_controller.offsetAt(line, column),
    ]..sort();
    if (places.isEmpty) return;
    final caret = _controller.selection.baseOffset;
    goTo(
      back
          ? places.lastWhere((p) => p < caret, orElse: () => places.last)
          : places.firstWhere((p) => p > caret, orElse: () => places.first),
    );
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (_chord(key)) return KeyEventResult.handled;
    // The list of suggestions has the arrows, Enter and Tab while it is open.
    final open = _completions.isNotEmpty && !_carets.several;
    if (!open && _carets.handleKey(event)) {
      _leaving = false;
      _hide();
      final caret = _controller.selection.baseOffset;
      if (caret >= 0) _scrollTo(caret);
      return KeyEventResult.handled;
    }
    if (open) return _listKey(key);
    if (key == LogicalKeyboardKey.escape) {
      if (_signature != null) {
        setState(() => _signature = null);
        return KeyEventResult.handled;
      }
      if (_finding) {
        _closeFind();
        return KeyEventResult.handled;
      }
      _leaving = true;
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight) {
      return KeyEventResult.ignored;
    }
    final leaving = _leaving;
    _leaving = false;
    final keys = HardwareKeyboard.instance;
    final value = _controller.value;
    if (keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        !value.selection.isValid ||
        value.composing.isValid) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.tab) {
      if (leaving) return KeyEventResult.ignored;
      final back = keys.isShiftPressed;
      _edit(
        (v) =>
            widget.onTab?.call(v, back: back) ?? (back ? outdent : indent)(v),
      );
      return KeyEventResult.handled;
    }
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    if (enter && !keys.isShiftPressed) {
      if (widget.onNewLine case final newLine?) {
        _edit(newLine);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _listKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      final by = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
      setState(
        () => _selected = (_selected + by) % _completions.length,
      );
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.tab) {
      _accept(_completions[_selected]);
    } else if (key == LogicalKeyboardKey.escape) {
      _hide();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Map<ShortcutActivator, VoidCallback> _bindings() => {
    // Go to line is Ctrl+G everywhere; Cmd+G finds the next match.
    const SingleActivator(LogicalKeyboardKey.keyG, control: true): askLine,
    const SingleActivator(LogicalKeyboardKey.keyG, meta: true): () =>
        _findAgain(back: false),
    const SingleActivator(LogicalKeyboardKey.f3): () => _findAgain(back: false),
    const SingleActivator(LogicalKeyboardKey.f3, shift: true): () =>
        _findAgain(back: true),
    const SingleActivator(LogicalKeyboardKey.f8): () => _problem(back: false),
    const SingleActivator(LogicalKeyboardKey.f8, shift: true): () =>
        _problem(back: true),
    const SingleActivator(LogicalKeyboardKey.keyH, control: true): openFind,
    const SingleActivator(LogicalKeyboardKey.keyF, meta: true, alt: true):
        openFind,
    const SingleActivator(LogicalKeyboardKey.space, control: true): () =>
        _complete(asked: true),
    const SingleActivator(
      LogicalKeyboardKey.space,
      control: true,
      shift: true,
    ): showParameters,
    const SingleActivator(LogicalKeyboardKey.f2): renameSymbol,
    for (final meta in const [false, true])
      SingleActivator(
        LogicalKeyboardKey.period,
        control: !meta,
        meta: meta,
      ): showNameActions,
    const SingleActivator(LogicalKeyboardKey.f12): goToDefinition,
    const SingleActivator(LogicalKeyboardKey.f12, shift: true): findReferences,
    for (final meta in const [false, true]) ...{
      SingleActivator(LogicalKeyboardKey.keyF, control: !meta, meta: meta):
          openFind,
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
    ...widget.bindings,
  };

  CodeLayout _layoutOf(List<String> lines, TextStyle style, double? width) {
    final painter = width == null || width <= 0
        ? null
        : TextPainter(textDirection: TextDirection.ltr);
    final heights = <double>[];
    for (final (i, line) in lines.indexed) {
      var rows = 1;
      if (_isHidden(i)) {
        rows = 0;
      } else if (painter != null && line.isNotEmpty) {
        painter
          ..text = TextSpan(text: line, style: style)
          ..layout(maxWidth: width!);
        rows = max(1, painter.computeLineMetrics().length);
      }
      heights.add(rows * _lineHeight);
    }
    painter?.dispose();
    return CodeLayout(heights);
  }

  @override
  Widget build(BuildContext context) {
    final metrics = codeMetrics();
    final style = EditorFontScope.of(context).style(
      size: metrics.size,
      line: metrics.line,
      color: context.amped.text,
    );
    final measure = TextPainter(
      text: TextSpan(text: "M" * 20, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final charWidth = measure.width / 20;
    _lineHeight = measure.preferredLineHeight;
    measure.dispose();
    final strings = widget.strings;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) =>
          _focus.hasPrimaryFocus ? _key(node, event) : KeyEventResult.ignored,
      child: CallbackShortcuts(
        bindings: _bindings(),
        child: Semantics(
          label: strings.editor,
          child: ColoredBox(
            color: context.amped.code,
            child: Column(
              children: [
                if (_finding)
                  FindBar(
                    strings: strings,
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
                if (_asking)
                  LineBar(
                    label: strings.goToLine,
                    onGo: _goToLine,
                    onClose: _closeLine,
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        _Code(this, constraints, style, charWidth),
                  ),
                ),
                if (_signature case final signature?)
                  SignatureHint(
                    signature: signature,
                    label: strings.parameterHints,
                  ),
                if (_completions.isNotEmpty)
                  Suggestions(
                    completions: _completions,
                    selected: _selected,
                    onPick: _accept,
                    label: strings.suggestions,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The gutter, the text and the minimap, in the room [constraints] gives.
class _Code extends StatelessWidget {
  const _Code(this.editor, this.constraints, this.style, this.charWidth);

  final CodeEditorState editor;
  final BoxConstraints constraints;
  final TextStyle style;
  final double charWidth;

  @override
  Widget build(BuildContext context) {
    final widget = editor.widget;
    final controller = editor._controller;
    final lines = controller.text.split("\n");
    const scrollbar = 12.0;
    // The gutter's room is taken off before the text is wrapped.
    final swatches = widget.swatches?.call(controller.text) ?? const {};
    final gutter =
        max(54.0, 8.0 * "${lines.length}".length + 40) +
        (swatches.isEmpty ? 0 : CodeGutter.swatchRoom);
    CodeLayout wrapped(double viewport) => editor._layoutOf(
      lines,
      style,
      widget.wrap ? viewport - 2 * _padSide - scrollbar : null,
    );
    // The text in small, where there is room for it beside the code and more
    // of it than fits, counting the rows that wrapping adds.
    final mapped =
        constraints.maxWidth > 560 &&
        (lines.length * editor._lineHeight > constraints.maxHeight ||
            widget.wrap &&
                wrapped(constraints.maxWidth - gutter).height >
                    constraints.maxHeight);
    final viewport =
        constraints.maxWidth - gutter - (mapped ? Minimap.width : 0);
    final longest = lines.fold<int>(0, (m, l) => max(m, l.length));
    final width = widget.wrap
        ? viewport
        : max(viewport, longest * charWidth + 2 * _padSide + 48);
    final layout = wrapped(viewport);
    editor._layout = layout;
    final text = _Text(
      editor,
      layout,
      style,
      charWidth,
      max(constraints.maxHeight, _padTop + layout.height + _padBottom),
    );
    final vertical = RawScrollbar(
      controller: editor._vertical,
      thumbColor: context.amped.track,
      thickness: 8,
      radius: const Radius.circular(4),
      child: SizedBox(
        width: width,
        child: SingleChildScrollView(
          controller: editor._vertical,
          child: text,
        ),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CodeGutter(
          layout: layout,
          scroll: editor._vertical,
          style: style,
          top: _padTop,
          regions: editor._regions,
          folded: editor._folds,
          onFold: (line) =>
              editor._fold(line, folded: !editor._folds.contains(line)),
          breakpoints: widget.breakpoints,
          currentLine: widget.currentLine,
          errorLine: widget.errorLine,
          onTapLine: widget.onToggleBreakpoint,
          foldLabel: widget.strings.fold,
          unfoldLabel: widget.strings.unfold,
          swatches: swatches,
          onTapSwatch: widget.onTapSwatch,
          swatchLabel: widget.strings.editColor,
        ),
        Expanded(
          child: widget.wrap
              ? vertical
              : RawScrollbar(
                  controller: editor._horizontal,
                  scrollbarOrientation: ScrollbarOrientation.bottom,
                  thumbColor: context.amped.track,
                  thickness: 8,
                  radius: const Radius.circular(4),
                  child: SingleChildScrollView(
                    controller: editor._horizontal,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: width,
                      height: constraints.maxHeight,
                      child: vertical,
                    ),
                  ),
                ),
        ),
        if (mapped)
          Minimap(
            lines: lines,
            spans: controller.spans,
            scroll: editor._vertical,
            lineHeight: editor._lineHeight,
            layout: layout,
            errors: {
              if (widget.errorLine case final line?) line - 1,
              for (final (line, _) in widget.problemPlaces)
                if (!widget.warningLines.contains(line)) line - 1,
            },
            warnings: {for (final line in widget.warningLines) line - 1},
          ),
      ],
    );
  }
}

/// The text, with what is drawn behind and over it.
class _Text extends StatelessWidget {
  const _Text(
    this.editor,
    this.layout,
    this.style,
    this.charWidth,
    this.height,
  );

  final CodeEditorState editor;
  final CodeLayout layout;
  final TextStyle style;
  final double charWidth;
  final double height;

  @override
  Widget build(BuildContext context) {
    final widget = editor.widget;
    final controller = editor._controller;
    final focus = editor._focus;
    final selection = controller.selection;
    final cursor = controller.link == null
        ? SystemMouseCursors.text
        : SystemMouseCursors.click;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: CodeCaretLayer(
        carets: editor._carets,
        focusNode: focus,
        color: context.amped.text,
        selectionColor: context.amped.selection,
        child: editor._gestures.buildGestureDetector(
          behavior: HitTestBehavior.translucent,
          child: MouseRegion(
            cursor: cursor,
            onHover: editor._point,
            onExit: (_) => editor._leave(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Stack(
                key: editor._stack,
                children: [
                  if (selection.isValid && selection.isCollapsed)
                    _Band(
                      layout,
                      editor._lineOf(selection.baseOffset),
                      context.amped.text.withValues(alpha: 0.05),
                      key: const ValueKey("caretLine"),
                    ),
                  if (widget.errorLine case final line?)
                    if (line >= 1 && line <= layout.count)
                      _Band(layout, line - 1, context.amped.errorLine),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        key: const ValueKey("indentGuides"),
                        painter: _IndentGuides(
                          palette: context.amped,
                          indentLevels(controller.text),
                          layout,
                          charWidth * 2,
                        ),
                      ),
                    ),
                  ),
                  if (widget.ruler case final column?)
                    Positioned(
                      key: const ValueKey("ruler"),
                      left: _padSide + column * charWidth,
                      top: 0,
                      bottom: 0,
                      width: 1,
                      child: ColoredBox(color: context.amped.line),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      _padSide,
                      _padTop,
                      _padSide,
                      _padBottom,
                    ),
                    child: EditableText(
                      key: editor.editableTextKey,
                      rendererIgnoresPointer: true,
                      controller: controller,
                      focusNode: focus,
                      undoController: widget.undoController,
                      inputFormatters: [
                        editor._carets.formatter(widget.typing),
                      ],
                      contextMenuBuilder: (context, state) =>
                          ValueListenableBuilder<ClipboardStatus>(
                            valueListenable: state.clipboardStatus,
                            builder: (context, _, _) => CodeContextMenu(
                              state: state,
                              focus: focus,
                              strings: widget.strings,
                              assist: widget.assist,
                            ),
                          ),
                      style: style.copyWith(color: context.amped.text),
                      // Every line is held to one height, except while some
                      // are folded: then the floor under them is next to
                      // nothing, for those to take no room.
                      strutStyle: editor._folds.isEmpty
                          ? StrutStyle.fromTextStyle(
                              style,
                              forceStrutHeight: true,
                            )
                          : const StrutStyle(
                              fontSize: 0.001,
                              height: 0.001,
                              leading: 0,
                            ),
                      cursorColor: context.amped.text,
                      backgroundCursorColor: context.amped.muted,
                      selectionColor: context.amped.selection,
                      cursorWidth: 1.5,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      autocorrect: false,
                      enableSuggestions: false,
                      smartDashesType: SmartDashesType.disabled,
                      smartQuotesType: SmartQuotesType.disabled,
                      mouseCursor: cursor,
                      scrollPhysics: const NeverScrollableScrollPhysics(),
                    ),
                  ),
                  if (editor._hover case (final said, final at))
                    Positioned(
                      left: at.dx,
                      top: at.dy,
                      child: HoverCard(hover: said),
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

/// A color across the whole width behind one line.
class _Band extends StatelessWidget {
  const _Band(this.layout, this.line, this.color, {super.key});

  final CodeLayout layout;
  final int line;
  final Color color;

  @override
  Widget build(BuildContext context) => Positioned(
    top: _padTop + layout.top(line),
    left: 0,
    right: 0,
    height: line < layout.count ? layout.heights[line] : 0,
    child: ColoredBox(color: color),
  );
}

// Puts the caret where it is clicked, and selects by dragging, by a double
// click for a word and by a triple click for a line. A Ctrl or Cmd click goes
// to a definition.
class _Gestures extends TextSelectionGestureDetectorBuilder {
  _Gestures(this.editor) : super(delegate: editor);

  final CodeEditorState editor;

  @override
  void onSingleTapUp(TapDragUpDetails details) {
    final keys = HardwareKeyboard.instance;
    final command = keys.isControlPressed || keys.isMetaPressed;
    super.onSingleTapUp(details);
    editor.editableTextKey.currentState?.requestKeyboard();
    if (command) editor.goToDefinition();
  }
}

/// A faint line down each step of indentation.
class _IndentGuides extends CustomPainter {
  const _IndentGuides(
    this.levels,
    this.layout,
    this.step, {
    required this.palette,
  });

  final AmpedPalette palette;

  /// How deep each line is.
  final List<int> levels;
  final CodeLayout layout;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = palette.text.withValues(alpha: 0.1);
    for (var row = 0; row < min(levels.length, layout.count); row++) {
      for (var i = 0; i < levels[row]; i++) {
        canvas.drawRect(
          Rect.fromLTWH(
            _padSide + i * step,
            _padTop + layout.top(row),
            1,
            layout.heights[row],
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_IndentGuides old) =>
      old.palette != palette ||
      !listEquals(old.levels, levels) ||
      !listEquals(old.layout.heights, layout.heights) ||
      old.step != step;
}
