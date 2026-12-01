import "dart:math";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

const String _indent = "  ";

/// A preset's text, colored by what each part of it is, with [errorLine]
/// marked.
class PresetCodeController extends TextEditingController {
  PresetCodeController({super.text});

  /// The line to mark as wrong, from 1.
  int? get errorLine => _errorLine;
  int? _errorLine;

  set errorLine(int? line) {
    if (line == _errorLine) return;
    _errorLine = line;
    notifyListeners();
  }

  /// The website studio's colors.
  static const Map<PresetSpanKind, Color> _colors = {
    PresetSpanKind.comment: Color(0xFF8D8A9E),
    PresetSpanKind.keyword: Color(0xFFD8A6FF),
    PresetSpanKind.header: Color(0xFFFFB86B),
    PresetSpanKind.property: Color(0xFF8CC8FF),
    PresetSpanKind.value: Color(0xFFE6E1F0),
    PresetSpanKind.string: Color(0xFFA8E08C),
    PresetSpanKind.number: Color(0xFFFFD68A),
    PresetSpanKind.color: Color(0xFFFF9EC4),
    PresetSpanKind.function: Color(0xFF7FE0D4),
    PresetSpanKind.builtin: Color(0xFF9DB4FF),
    PresetSpanKind.control: Color(0xFFF2A3F2),
    PresetSpanKind.operator: Color(0xFFB9B5C8),
  };

  String? _colored;
  List<PresetSpan> _highlight = const [];

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final source = text;
    if (_colored != source) {
      _colored = source;
      _highlight = highlightPreset(source);
    }
    final (errorStart, errorEnd) = _errorRange(source);
    final wrong = TextStyle(
      backgroundColor: Theme.of(
        context,
      ).colorScheme.error.withValues(alpha: 0.28),
    );
    final children = <TextSpan>[];
    var at = 0;
    // The text up to [end] in [color], split where the marked line starts
    // and stops.
    void add(int end, Color? color) {
      while (at < end) {
        final marked = at >= errorStart && at < errorEnd;
        var stop = end;
        if (errorStart > at) stop = min(stop, errorStart);
        if (marked) stop = min(stop, errorEnd);
        final plain = color == null ? null : TextStyle(color: color);
        children.add(
          TextSpan(
            text: source.substring(at, stop),
            style: marked ? wrong.merge(plain) : plain,
          ),
        );
        at = stop;
      }
    }

    for (final span in _highlight) {
      add(span.start, null);
      add(span.end, _colors[span.kind]);
    }
    add(source.length, null);
    return TextSpan(style: style, children: children);
  }

  (int, int) _errorRange(String source) {
    final line = _errorLine;
    if (line == null) return (-1, -1);
    final start = offsetOf(source, line, 1);
    final end = source.indexOf("\n", start);
    return (start, end < 0 ? source.length : end);
  }

  /// Where [line] and [column], both from 1, are in [source].
  static int offsetOf(String source, int line, int column) {
    final lines = source.split("\n");
    final index = (line - 1).clamp(0, lines.length - 1);
    var offset = 0;
    for (var i = 0; i < index; i++) {
      offset += lines[i].length + 1;
    }
    return offset + (column - 1).clamp(0, lines[index].length);
  }

  /// The line the caret is on, from 1.
  int get caretLine {
    final at = selection.isValid ? selection.start : 0;
    return "\n".allMatches(text.substring(0, at)).length + 1;
  }

  /// [value] with what Enter types: a new line indented as the one before,
  /// and further after what opens a block.
  static TextEditingValue newLine(TextEditingValue value) {
    final selection = value.selection;
    final before = value.text.substring(0, selection.start);
    final line = before.substring(before.lastIndexOf("\n") + 1);
    var space = RegExp(r"^[ \t]*").firstMatch(line)![0]!;
    final trimmed = line.trim();
    final comment = presetCommentStart(trimmed);
    final code = comment < 0 ? trimmed : trimmed.substring(0, comment).trim();
    if (code.startsWith("repeat ") ||
        "(".allMatches(code).length > ")".allMatches(code).length) {
      space += _indent;
    }
    return _typed(value, "\n$space");
  }

  /// [value] with what Tab does: it indents, or with [back] takes an indent
  /// away. A selection over several lines moves them all.
  static TextEditingValue tab(TextEditingValue value, {bool back = false}) {
    final text = value.text;
    final start = value.selection.start, end = value.selection.end;
    final several = text.substring(start, end).contains("\n");
    if (!back && !several) return _typed(value, _indent);
    final from = start == 0 ? 0 : text.lastIndexOf("\n", start - 1) + 1;
    var to = text.indexOf(
      "\n",
      end > start && text[end - 1] == "\n" ? end - 1 : end,
    );
    if (to < 0) to = text.length;
    final lines = text.substring(from, to).split("\n");
    final shifted = [
      for (final line in lines)
        back
            ? line.replaceFirst(RegExp("^( {1,${_indent.length}}|\t)"), "")
            : (line.isEmpty ? line : "$_indent$line"),
    ];
    final result = shifted.join("\n");
    if (result == text.substring(from, to)) return value;
    final caret = (start + shifted.first.length - lines.first.length).clamp(
      from,
      from + result.length,
    );
    return TextEditingValue(
      text: text.replaceRange(from, to, result),
      selection: several
          ? TextSelection(
              baseOffset: from,
              extentOffset: from + result.length,
            )
          : TextSelection.collapsed(offset: caret),
    );
  }

  static TextEditingValue _typed(TextEditingValue value, String typed) {
    final selection = value.selection;
    return TextEditingValue(
      text: value.text.replaceRange(selection.start, selection.end, typed),
      selection: TextSelection.collapsed(
        offset: selection.start + typed.length,
      ),
    );
  }
}

/// The studio's code editor: a preset's text with line numbers, which don't
/// wrap. Tab indents; Escape, then Tab, moves on to the next control.
class PresetCodeEditor extends StatefulWidget {
  const PresetCodeEditor({
    required this.controller,
    required this.focusNode,
    required this.scroll,
    super.key,
  });

  final PresetCodeController controller;
  final FocusNode focusNode;
  final ScrollController scroll;

  /// The height of each line.
  static const double lineHeight = 18;

  static const TextStyle style = TextStyle(
    fontFamily: "Menlo",
    fontFamilyFallback: ["Consolas", "DejaVu Sans Mono", "monospace"],
    fontSize: 13,
    height: lineHeight / 13,
    letterSpacing: 0,
  );

  @override
  State<PresetCodeEditor> createState() => _PresetCodeEditorState();
}

class _PresetCodeEditorState extends State<PresetCodeEditor> {
  /// Whether Escape was just pressed, so that Tab moves on.
  bool _leaving = false;

  /// The text whose width was last measured, and the width.
  String? _measured;
  double _textWidth = 0;

  @override
  void initState() {
    super.initState();
    widget.focusNode.onKeyEvent = _key;
  }

  @override
  void didUpdateWidget(PresetCodeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.focusNode.onKeyEvent = _key;
  }

  @override
  void dispose() {
    widget.focusNode.onKeyEvent = null;
    super.dispose();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      setState(() => _leaving = true);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight) {
      return KeyEventResult.ignored;
    }
    final leaving = _leaving;
    if (leaving) setState(() => _leaving = false);
    final keys = HardwareKeyboard.instance;
    final value = widget.controller.value;
    if (keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        !value.selection.isValid ||
        value.composing.isValid) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.tab) {
      if (leaving) return KeyEventResult.ignored;
      widget.controller.value = PresetCodeController.tab(
        value,
        back: keys.isShiftPressed,
      );
      return KeyEventResult.handled;
    }
    if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        !keys.isShiftPressed) {
      widget.controller.value = PresetCodeController.newLine(value);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  double _widthOf(String source) {
    if (_measured != source) {
      _measured = source;
      final painter = TextPainter(
        text: TextSpan(text: source, style: PresetCodeEditor.style),
        textDirection: TextDirection.ltr,
      )..layout();
      _textWidth = painter.width;
      painter.dispose();
    }
    return _textWidth;
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    const padding = 8.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ColoredBox(
            color: const Color(0xFF16131F),
            child: ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) {
                final source = widget.controller.text;
                final count = "\n".allMatches(source).length + 1;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 12 + 8.0 * "$count".length + 8,
                      child: ClipRect(
                        child: CustomPaint(
                          painter: _LineNumbers(
                            count: count,
                            errorLine: widget.controller.errorLine,
                            scroll: widget.scroll,
                            top: padding,
                            color: const Color(0xFF6F6B80),
                            errorColor: theme.colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          // Room past the longest line, for the caret.
                          final width = max(
                            constraints.maxWidth,
                            _widthOf(source) + 48,
                          );
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: width,
                              height: constraints.maxHeight,
                              child: TextField(
                                controller: widget.controller,
                                focusNode: widget.focusNode,
                                scrollController: widget.scroll,
                                expands: true,
                                maxLines: null,
                                autocorrect: false,
                                enableSuggestions: false,
                                smartDashesType: SmartDashesType.disabled,
                                smartQuotesType: SmartQuotesType.disabled,
                                textAlignVertical: TextAlignVertical.top,
                                style: PresetCodeEditor.style.copyWith(
                                  color: const Color(0xFFE6E1F0),
                                ),
                                strutStyle: StrutStyle.fromTextStyle(
                                  PresetCodeEditor.style,
                                  forceStrutHeight: true,
                                ),
                                decoration: const InputDecoration(
                                  isCollapsed: true,
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.all(padding),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Text(
            _leaving
                ? localizations.visStudioTabLeaves
                : localizations.visStudioTabIndents,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _LineNumbers extends CustomPainter {
  _LineNumbers({
    required this.count,
    required this.errorLine,
    required this.scroll,
    required this.top,
    required this.color,
    required this.errorColor,
  }) : super(repaint: scroll);

  final int count;
  final int? errorLine;
  final ScrollController scroll;
  final double top;
  final Color color;
  final Color errorColor;

  @override
  void paint(Canvas canvas, Size size) {
    const height = PresetCodeEditor.lineHeight;
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    final first = max(0, ((offset - top) / height).floor());
    final last = min(count, first + (size.height / height).ceil() + 1);
    for (var i = first; i < last; i++) {
      final painter = TextPainter(
        text: TextSpan(
          text: "${i + 1}",
          style: PresetCodeEditor.style.copyWith(
            color: i + 1 == errorLine ? errorColor : color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter
        ..paint(
          canvas,
          Offset(size.width - painter.width - 8, top + i * height - offset),
        )
        ..dispose();
    }
  }

  @override
  bool shouldRepaint(_LineNumbers oldDelegate) =>
      oldDelegate.count != count ||
      oldDelegate.errorLine != errorLine ||
      oldDelegate.color != color ||
      oldDelegate.errorColor != errorColor;
}
