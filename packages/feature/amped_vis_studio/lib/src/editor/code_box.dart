import "dart:async";
import "dart:math";

import "package:amped_code_editor/amped_code_editor.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "../model/session.dart";
import "../theme/colors.dart";
import "../theme/icons.dart";
import "../theme/text.dart";
import "../ui/menu.dart";
import "code_controller.dart";

/// The size of the code and the height of its lines: larger where the screen
/// is touched, as a phone zooms in on small text.
({double size, double line}) codeMetrics() {
  final touch =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  return touch ? (size: 16.0, line: 24.0) : (size: 13.0, line: 20.0);
}

/// The preset's code, with line numbers beside it and colors in it.
class CodeBox extends StatefulWidget {
  const CodeBox({required this.session, required this.wrap, super.key});

  final StudioSession session;
  final bool wrap;

  @override
  State<CodeBox> createState() => _CodeBoxState();
}

const double _padTop = 10;
const double _padBottom = 40;
const double _padSide = 12;

class _CodeBoxState extends State<CodeBox>
    implements EditorHandle, TextSelectionGestureDetectorBuilderDelegate {
  final ScrollController _vertical = ScrollController();
  final ScrollController _horizontal = ScrollController();
  final FocusNode _focus = FocusNode(debugLabel: "Preset code");

  // What puts the caret where it is clicked, and selects by dragging, by a
  // double click for a word and by a triple click for a line.
  @override
  final GlobalKey<EditableTextState> editableTextKey =
      GlobalKey<EditableTextState>();

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => true;

  late final TextSelectionGestureDetectorBuilder _gestures =
      TextSelectionGestureDetectorBuilder(delegate: this);

  late CodeCarets _carets = _caretsOf(widget.session);

  CodeCarets _caretsOf(StudioSession session) => CodeCarets(
    session.document.code,
    comments: () => CodeLanguage.preset.comments,
  );

  /// Whether Escape was just pressed, so that Tab moves on.
  bool _leaving = false;

  PresetCodeController get _code => widget.session.document.code;

  @override
  void initState() {
    super.initState();
    widget.session.editor = this;
    _focus
      ..onKeyEvent = _key
      ..addListener(_focusChanged);
    _code.addListener(_changed);
    // The browser's own menu has nothing to edit in a canvas.
    if (kIsWeb) unawaited(BrowserContextMenu.disableContextMenu());
  }

  @override
  void didUpdateWidget(CodeBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.document.code.removeListener(_changed);
      if (oldWidget.session.editor == this) oldWidget.session.editor = null;
      widget.session.editor = this;
      _code.addListener(_changed);
      _carets.dispose();
      _carets = _caretsOf(widget.session);
    }
  }

  @override
  void dispose() {
    if (kIsWeb) unawaited(BrowserContextMenu.enableContextMenu());
    if (widget.session.editor == this) widget.session.editor = null;
    _code.removeListener(_changed);
    _carets.dispose();
    _focus.dispose();
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (!_focus.hasFocus) widget.session.editorBlurred();
  }

  String? _shownText;
  (int, int)? _shownError;

  void _changed() {
    // The caret moving is no change to what is drawn here.
    if (_shownText == _code.text && _shownError == _code.errorPlace) return;
    if (mounted) setState(() {});
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (_carets.handleKey(event)) {
      _leaving = false;
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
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
    final value = _code.value;
    if (keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        !value.selection.isValid ||
        value.composing.isValid) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.tab) {
      if (leaving) return KeyEventResult.ignored;
      _code.value = PresetCodeController.tab(value, back: keys.isShiftPressed);
      return KeyEventResult.handled;
    }
    if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        !keys.isShiftPressed) {
      _code.value = PresetCodeController.newLine(value);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void focus() => _focus.requestFocus();

  @override
  void goTo(int line, int column) {
    _focus.requestFocus();
    final at = PresetCodeController.offsetOf(_code.text, line, column);
    _code.selection = TextSelection.collapsed(offset: at);
    if (!_vertical.hasClients) return;
    final top = _padTop + (_layout?.top(line - 1) ?? 0);
    final position = _vertical.position;
    if (top < position.pixels ||
        top > position.pixels + position.viewportDimension - 40) {
      _vertical.jumpTo(
        (top - position.viewportDimension / 3).clamp(
          0.0,
          position.maxScrollExtent,
        ),
      );
    }
  }

  _Layout? _layout;

  @override
  Widget build(BuildContext context) {
    final metrics = codeMetrics();
    final style = AmpedText.code(size: metrics.size, lineHeight: metrics.line);
    final text = _code.text;
    _shownText = text;
    _shownError = _code.errorPlace;
    final lines = text.split("\n");
    final charWidth = _charWidth(style);
    final digits = "${lines.length}".length;
    final gutter = max(3.4 * metrics.size, digits * charWidth + 16) + 1;
    return DecoratedBox(
      decoration: const BoxDecoration(color: AmpedColors.code),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: gutter,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(right: BorderSide(color: AmpedColors.line)),
              ),
              child: ClipRect(
                child: ExcludeSemantics(
                  child: ListenableBuilder(
                    listenable: _vertical,
                    builder: (context, _) => CustomPaint(
                      painter: _Numbers(
                        layoutOf: () => _layout,
                        offset: _vertical.hasClients ? _vertical.offset : 0,
                        style: style,
                        lineHeight: metrics.line,
                        top: _padTop,
                        errorLine: _code.errorLine,
                        count: lines.length,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const scrollbar = 12.0;
                final room =
                    constraints.maxWidth -
                    2 * _padSide -
                    (widget.wrap ? scrollbar : 0);
                final longest = lines.fold<int>(0, (m, l) => max(m, l.length));
                final contentWidth = widget.wrap
                    ? constraints.maxWidth
                    : max(
                        constraints.maxWidth,
                        longest * charWidth + 2 * _padSide + 48,
                      );
                _layout = _Layout.of(
                  lines,
                  style: style,
                  lineHeight: metrics.line,
                  width: widget.wrap ? room : null,
                );
                final editor = _EditorBody(
                  carets: _carets,
                  layout: _layout!,
                  errorLine: _code.errorLine,
                  gestures: _gestures,
                  editableTextKey: editableTextKey,
                  // The menu of a right click. The clipboard is looked at as it opens,
                  // and the menu follows.
                  contextMenuBuilder: (context, state) =>
                      ValueListenableBuilder<ClipboardStatus>(
                        valueListenable: state.clipboardStatus,
                        builder: (context, _, _) =>
                            _CodeContextMenu(state: state, focus: _focus),
                      ),
                  controller: _code,
                  focusNode: _focus,
                  undoController: widget.session.history,
                  style: style,
                  lineHeight: metrics.line,
                  room: constraints.hasBoundedHeight
                      ? constraints.maxHeight
                      : 0,
                );
                final vertical = RawScrollbar(
                  controller: _vertical,
                  thumbColor: const Color(0x40FFFFFF),
                  thickness: 8,
                  radius: const Radius.circular(4),
                  child: SizedBox(
                    width: contentWidth,
                    child: SingleChildScrollView(
                      controller: _vertical,
                      child: editor,
                    ),
                  ),
                );
                if (widget.wrap) return vertical;
                return RawScrollbar(
                  controller: _horizontal,
                  scrollbarOrientation: ScrollbarOrientation.bottom,
                  thumbColor: const Color(0x40FFFFFF),
                  thickness: 8,
                  radius: const Radius.circular(4),
                  child: SingleChildScrollView(
                    controller: _horizontal,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: contentWidth,
                      height: constraints.maxHeight,
                      child: vertical,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static final Map<TextStyle, double> _charWidths = {};

  static double _charWidth(TextStyle style) =>
      _charWidths.putIfAbsent(style, () {
        final painter = TextPainter(
          text: TextSpan(text: "M" * 20, style: style),
          textDirection: TextDirection.ltr,
        )..layout();
        final width = painter.width / 20;
        painter.dispose();
        return width;
      });
}

/// The text and the line with the error, in a box at least as tall as the
/// pane.
class _EditorBody extends StatelessWidget {
  const _EditorBody({
    required this.carets,
    required this.layout,
    required this.errorLine,
    required this.gestures,
    required this.editableTextKey,
    required this.contextMenuBuilder,
    required this.controller,
    required this.focusNode,
    required this.undoController,
    required this.style,
    required this.lineHeight,
    required this.room,
  });

  final CodeCarets carets;
  final _Layout layout;
  final int? errorLine;
  final TextSelectionGestureDetectorBuilder gestures;
  final GlobalKey<EditableTextState> editableTextKey;
  final EditableTextContextMenuBuilder contextMenuBuilder;
  final TextEditingController controller;
  final FocusNode focusNode;
  final UndoHistoryController undoController;
  final TextStyle style;
  final double lineHeight;
  final double room;

  @override
  Widget build(BuildContext context) {
    // At least the pane, so that a click anywhere in it is the editor's.
    final height = max(room, _padTop + layout.height + _padBottom);
    return CodeCaretLayer(
      carets: carets,
      focusNode: focusNode,
      child: gestures.buildGestureDetector(
        behavior: HitTestBehavior.translucent,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Stack(
            children: [
              // The line with the error, across the whole box.
              if (errorLine case final line?)
                if (line >= 1 && line <= layout.rows.length)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: _padTop + layout.top(line - 1),
                    height: layout.rows[line - 1] * lineHeight,
                    child: const ColoredBox(color: AmpedColors.errorLine),
                  ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  _padSide,
                  _padTop,
                  _padSide,
                  _padBottom,
                ),
                child: EditableText(
                  key: editableTextKey,
                  rendererIgnoresPointer: true,
                  inputFormatters: [carets.formatter()],
                  contextMenuBuilder: contextMenuBuilder,
                  controller: controller,
                  focusNode: focusNode,
                  undoController: undoController,
                  style: style.copyWith(color: AmpedColors.text),
                  strutStyle: StrutStyle(
                    fontFamily: style.fontFamily,
                    package: "amped_vis_studio",
                    fontSize: style.fontSize,
                    height: lineHeight / style.fontSize!,
                    forceStrutHeight: true,
                  ),
                  cursorColor: const Color(0xFFFFFFFF),
                  backgroundCursorColor: AmpedColors.muted,
                  selectionColor: AmpedColors.selection,
                  cursorWidth: 1.5,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  autocorrect: false,
                  enableSuggestions: false,
                  smartDashesType: SmartDashesType.disabled,
                  smartQuotesType: SmartQuotesType.disabled,
                  mouseCursor: SystemMouseCursors.text,
                  scrollPhysics: const NeverScrollableScrollPhysics(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The menu of a right click: cut, copy, paste and select all, where they
/// apply.
class _CodeContextMenu extends StatelessWidget {
  const _CodeContextMenu({required this.state, required this.focus});

  final EditableTextState state;
  final FocusNode focus;

  @override
  Widget build(BuildContext context) {
    const labels = {
      ContextMenuButtonType.cut: "Cut",
      ContextMenuButtonType.copy: "Copy",
      ContextMenuButtonType.paste: "Paste",
      ContextMenuButtonType.selectAll: "Select all",
    };
    const icons = {
      ContextMenuButtonType.cut: StudioIcon.cut,
      ContextMenuButtonType.copy: StudioIcon.copy,
      ContextMenuButtonType.paste: StudioIcon.paste,
      ContextMenuButtonType.selectAll: StudioIcon.selectAll,
    };
    // All four are there; one that does nothing here is dimmed: cut and copy
    // with nothing selected, paste with no text on the clipboard.
    final value = state.textEditingValue;
    final selected = !value.selection.isCollapsed;
    final enabled = {
      ContextMenuButtonType.cut: selected,
      ContextMenuButtonType.copy: selected,
      ContextMenuButtonType.paste:
          state.clipboardStatus.value == ClipboardStatus.pasteable,
      ContextMenuButtonType.selectAll:
          value.text.isNotEmpty &&
          (value.selection.start != 0 ||
              value.selection.end != value.text.length),
    };
    final available = {
      for (final item in state.contextMenuButtonItems)
        if (item.onPressed != null && enabled[item.type] == true)
          item.type: item,
    };
    final anchor = state.contextMenuAnchors.primaryAnchor;
    final screen = MediaQuery.sizeOf(context);
    final entries = <StudioMenuEntry<ContextMenuButtonItem>>[];
    for (final type in labels.keys) {
      if (type == ContextMenuButtonType.selectAll) {
        entries.add(const StudioMenuEntry.separator());
      }
      final item = available[type];
      entries.add(
        StudioMenuEntry(
          value: item ?? ContextMenuButtonItem(type: type, onPressed: null),
          label: labels[type]!,
          icon: icons[type],
          enabled: item != null,
        ),
      );
    }
    return Stack(
      children: [
        Positioned(
          left: anchor.dx.clamp(0.0, max(0.0, screen.width - 200)),
          top: anchor.dy.clamp(0.0, max(0.0, screen.height - 200)),
          child: TapRegion(
            onTapOutside: (_) => state.hideToolbar(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 160),
              child: IntrinsicWidth(
                child: StudioMenuBox<ContextMenuButtonItem>(
                  entries: entries,
                  onClose: () {
                    state.hideToolbar();
                    focus.requestFocus();
                  },
                  onSelected: (item) {
                    item.onPressed?.call();
                    state.hideToolbar();
                    focus.requestFocus();
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// How many rows each line of the code takes, and so where each starts.
class _Layout {
  _Layout(this.rows, this.lineHeight)
    : _tops = List<double>.filled(rows.length + 1, 0) {
    for (var i = 0; i < rows.length; i++) {
      _tops[i + 1] = _tops[i] + rows[i] * lineHeight;
    }
  }

  final List<int> rows;
  final double lineHeight;
  final List<double> _tops;

  double top(int line) => _tops[line.clamp(0, rows.length)];

  double get height => _tops.last;

  /// The rows of [lines] when they wrap at [width] (never when it is null).
  factory _Layout.of(
    List<String> lines, {
    required TextStyle style,
    required double lineHeight,
    required double? width,
  }) {
    if (width == null || width <= 0) {
      return _Layout(List<int>.filled(lines.length, 1), lineHeight);
    }
    final painter = TextPainter(textDirection: TextDirection.ltr);
    final rows = <int>[];
    for (final line in lines) {
      if (line.isEmpty) {
        rows.add(1);
        continue;
      }
      painter
        ..text = TextSpan(text: line, style: style)
        ..layout(maxWidth: width);
      rows.add(max(1, painter.computeLineMetrics().length));
    }
    painter.dispose();
    return _Layout(rows, lineHeight);
  }
}

class _Numbers extends CustomPainter {
  _Numbers({
    required this.layoutOf,
    required this.offset,
    required this.style,
    required this.lineHeight,
    required this.top,
    required this.errorLine,
    required this.count,
  });

  final _Layout? Function() layoutOf;
  final double offset;
  final TextStyle style;
  final double lineHeight;
  final double top;
  final int? errorLine;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final layout = layoutOf();
    if (layout == null) return;
    final painter = TextPainter(textDirection: TextDirection.ltr);
    for (var i = 0; i < min(count, layout.rows.length); i++) {
      final y = top + layout.top(i) - offset;
      final height = layout.rows[i] * lineHeight;
      if (y + height < 0) continue;
      if (y > size.height) break;
      final bad = i + 1 == errorLine;
      if (bad) {
        canvas.drawRect(
          Rect.fromLTWH(0, y, size.width, height),
          Paint()..color = AmpedColors.bad,
        );
      }
      painter
        ..text = TextSpan(
          text: "${i + 1}",
          style: style.copyWith(
            color: bad ? AmpedColors.onBad : AmpedColors.lineNumber,
          ),
        )
        ..layout();
      painter.paint(canvas, Offset(size.width - painter.width - 8, y));
    }
    painter.dispose();
  }

  @override
  bool shouldRepaint(_Numbers oldDelegate) => true;
}
