import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/foundation.dart";
import "package:flutter/rendering.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

/// A text field for a template with tokens in it. Each token is marked and
/// behaves as one character: the cursor steps over it, deleting takes all of
/// it, and it can be dragged to another place in the text. The tokens are
/// listed under the field as chips that are clicked to add at the cursor or
/// dragged to where they go.
class PreferenceTokenField extends StatefulWidget {
  const PreferenceTokenField({
    required this.value,
    required this.onChanged,
    this.legend = const [],
    this.decoration = const InputDecoration(),
    this.note,
    this.fallback,
    this.ending,
    super.key,
  });

  /// The text; a new one replaces what is in the field.
  final String value;

  /// Takes the text as it changes; null when it cannot be changed here.
  final ValueChanged<String>? onChanged;

  /// The tokens, as (token, meaning).
  final List<(String, String)> legend;

  final InputDecoration decoration;

  /// A line between the field and the tokens.
  final String? note;

  /// What an empty field stands for. It is filled in, to be edited, when the
  /// field is clicked, dragged over or given a chip.
  final String? fallback;

  /// What the text should go on ending in: a chip added with no cursor in the
  /// field goes ahead of it.
  final String? ending;

  @override
  State<PreferenceTokenField> createState() => _PreferenceTokenFieldState();
}

/// A token on its way to a place in the field: a new one, or the one at
/// [from].
@immutable
class _Dragged {
  const _Dragged(this.token, {this.from});

  final String token;
  final int? from;
}

class _PreferenceTokenFieldState extends State<PreferenceTokenField> {
  late final _controller = _TokenController(text: widget.value);
  final _focus = FocusNode();
  final _area = GlobalKey();

  /// Where each token of the text is drawn, inside [_area].
  List<(TextRange, Rect)> _spots = const [];

  @override
  void initState() {
    super.initState();
    _controller.addListener(_redraw);
    _focus.addListener(_focused);
  }

  void _focused() {
    if (_focus.hasFocus && widget.onChanged != null) _fill();
  }

  /// Puts the fallback in an empty field, as it is what an empty one means.
  bool _fill() {
    final fallback = widget.fallback;
    if (_controller.text.isNotEmpty || fallback == null) return false;
    _controller.value = TextEditingValue(
      text: fallback,
      selection: TextSelection.collapsed(offset: fallback.length),
    );
    return true;
  }

  @override
  void didUpdateWidget(PreferenceTokenField old) {
    super.didUpdateWidget(old);
    // Only a new value: one that is merely behind what was typed stays out.
    if (widget.value != old.value &&
        widget.value != _controller.text &&
        !_focus.hasFocus) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _redraw() => setState(() {});

  RenderEditable? get _editable {
    RenderEditable? found;
    void visit(Element element) {
      if (found != null) return;
      if (element case StatefulElement(:final EditableTextState state)) {
        found = state.renderEditable;
      } else {
        element.visitChildren(visit);
      }
    }

    _area.currentContext?.visitChildElements(visit);
    return found;
  }

  /// Finds the tokens on screen, once the text is laid out.
  void _locate(Duration _) {
    if (!mounted) return;
    final editable = _editable;
    final area = _area.currentContext?.findRenderObject() as RenderBox?;
    if (editable == null || area == null) return;
    final spots = [
      for (final range in _controller.tokenRanges)
        for (final box in editable.getBoxesForSelection(
          TextSelection(baseOffset: range.start, extentOffset: range.end),
        ))
          (
            range,
            _marked(editable, area, box),
          ),
    ];
    if (!listEquals(spots, _spots)) setState(() => _spots = spots);
  }

  /// Where the mark of the token drawn in [box] goes, inside [area]: as wide
  /// as the token, and as high as its line, so the smaller text has room.
  Rect _marked(RenderEditable editable, RenderBox area, TextBox box) {
    final text = box.toRect();
    final height = editable.preferredLineHeight;
    final line = Rect.fromCenter(
      center: text.center,
      width: text.width,
      height: height,
    );
    return area.globalToLocal(editable.localToGlobal(line.topLeft)) & line.size;
  }

  /// [offset], moved out of the token it falls inside.
  int _clear(int offset) {
    for (final range in _controller.tokenRanges) {
      if (offset > range.start && offset < range.end) {
        return offset - range.start < range.end - offset
            ? range.start
            : range.end;
      }
    }
    return offset;
  }

  void _put(String text, int cursor) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: cursor),
    );
    widget.onChanged?.call(text);
  }

  /// Adds [token] at the cursor, over what is selected, or at the end.
  void _add(String token) {
    // A field left empty stands for the fallback; one being typed in does not.
    final filled = !_focus.hasFocus && _fill();
    final text = _controller.text;
    final selection = _controller.selection;
    final ending = widget.ending;
    final last = ending != null && text.endsWith(ending)
        ? text.length - ending.length
        : text.length;
    final placed = !filled && selection.isValid;
    final start = placed ? selection.start : last;
    final end = placed ? selection.end : last;
    _put(text.replaceRange(start, end, token), start + token.length);
  }

  void _drop(DragTargetDetails<_Dragged> details) {
    final editable = _editable;
    if (editable == null) return;
    var to = _clear(editable.getPositionForPoint(details.offset).offset);
    final _Dragged(:token, :from) = details.data;
    var text = _controller.text;
    if (from != null) {
      final end = from + token.length;
      if (to >= from && to <= end) return;
      text = text.replaceRange(from, end, "");
      if (to > end) to -= token.length;
    }
    _put(text.replaceRange(to, to, token), to + token.length);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = widget.onChanged != null;
    _controller.tokens = [for (final (token, _) in widget.legend) token];
    // Clicking a chip is part of editing: the field keeps its cursor.
    return TextFieldTapRegion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              WidgetsBinding.instance.addPostFrameCallback(_locate);
              return Stack(
                key: _area,
                children: [
                  DragTarget<_Dragged>(
                    onWillAcceptWithDetails: (_) {
                      // Shows what there is to drop into.
                      if (enabled) _fill();
                      return enabled;
                    },
                    onAcceptWithDetails: _drop,
                    builder: (context, _, _) => PlatformTextField(
                      controller: _controller,
                      focusNode: _focus,
                      enabled: enabled,
                      autocorrect: false,
                      enableSuggestions: false,
                      // Wraps, so that every token stays in sight.
                      maxLines: null,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        _WholeTokens(_controller),
                        FilteringTextInputFormatter.singleLineFormatter,
                      ],
                      onChanged: widget.onChanged,
                      decoration: widget.decoration,
                    ),
                  ),
                  // Each token's rounded mark, over the field: some platforms
                  // fill theirs, which would hide one drawn behind.
                  for (final (range, rect) in _spots)
                    if (range.end <= _controller.text.length)
                      Positioned.fromRect(
                        rect: rect,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.22,
                              ),
                              border: Border.all(
                                color: theme.colorScheme.primary,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                  if (enabled)
                    for (final (range, rect) in _spots)
                      if (range.end <= _controller.text.length)
                        Positioned.fromRect(
                          rect: rect,
                          child: _Draggable(
                            _Dragged(
                              range.textInside(_controller.text),
                              from: range.start,
                            ),
                            // Lets a plain click through to the text.
                            behavior: HitTestBehavior.translucent,
                            child: const MouseRegion(
                              cursor: SystemMouseCursors.grab,
                              opaque: false,
                            ),
                          ),
                        ),
                ],
              );
            },
          ),
          if (widget.note != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                widget.note!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.hintColor,
                ),
              ),
            ),
          if (widget.legend.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: PreferenceLegend(
                widget.legend,
                onPick: enabled ? _add : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// Knows where the tokens are in the text, and keeps the cursor out of them.
class _TokenController extends TextEditingController {
  _TokenController({super.text});

  List<String> tokens = const [];

  /// Draws each token smaller than the text around it, and the text around it
  /// further apart, so that its mark has room inside and out. A token's braces
  /// are not seen: their width is the mark's padding.
  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    final ranges = tokenRanges;
    // Text being composed by an input method keeps its underline.
    if (ranges.isEmpty || (withComposing && value.isComposingRangeValid)) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final size = (style?.fontSize ?? 16) * 0.82;
    final token = TextStyle(fontSize: size, letterSpacing: 0);
    const hidden = TextStyle(color: Colors.transparent);
    const apart = TextStyle(letterSpacing: 5);
    final spans = <TextSpan>[];
    var from = 0;
    for (final range in ranges) {
      if (range.start > from) {
        spans.add(
          TextSpan(text: text.substring(from, range.start), style: apart),
        );
      }
      final whole = range.textInside(text);
      spans.add(
        whole.startsWith("{") && whole.endsWith("}")
            ? TextSpan(
                style: token,
                children: [
                  const TextSpan(text: "{", style: hidden),
                  TextSpan(text: whole.substring(1, whole.length - 1)),
                  const TextSpan(text: "}", style: hidden),
                ],
              )
            : TextSpan(text: whole, style: token),
      );
      from = range.end;
    }
    if (from < text.length) {
      spans.add(TextSpan(text: text.substring(from), style: apart));
    }
    return TextSpan(style: style, children: spans);
  }

  Iterable<RegExpMatch> get _matches => tokens.isEmpty
      ? const []
      : RegExp(tokens.map(RegExp.escape).join("|")).allMatches(text);

  List<TextRange> get tokenRanges => [
    for (final match in _matches) TextRange(start: match.start, end: match.end),
  ];

  @override
  set value(TextEditingValue next) {
    // Only a cursor on the move: what is typed goes where it was typed.
    final asked = next.selection;
    super.value = next.text == text && asked.isValid
        ? next.copyWith(
            selection: asked.copyWith(
              baseOffset: _outside(
                asked.baseOffset,
                before: selection.baseOffset,
                other: asked.extentOffset,
              ),
              extentOffset: _outside(
                asked.extentOffset,
                before: selection.extentOffset,
                other: asked.baseOffset,
              ),
            ),
          )
        : next;
  }

  /// [offset], moved out of the token it falls inside. A single step from
  /// [before] goes on past the token. Otherwise the end of a selection goes
  /// away from its [other] end, and a lone cursor to the nearer side.
  int _outside(int offset, {required int before, required int other}) {
    for (final range in tokenRanges) {
      if (offset > range.start && offset < range.end) {
        final forward = (offset - before).abs() == 1
            ? offset > before
            : offset != other
            ? offset > other
            : offset - range.start >= range.end - offset;
        return forward ? range.end : range.start;
      }
    }
    return offset;
  }
}

/// Widens a deletion that cuts into a token to take all of it.
class _WholeTokens extends TextInputFormatter {
  _WholeTokens(this.controller);

  final _TokenController controller;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final removed = oldValue.text.length - newValue.text.length;
    // What was deleted starts where the cursor is left.
    final at = newValue.selection.start;
    if (!oldValue.selection.isCollapsed ||
        !newValue.selection.isCollapsed ||
        removed <= 0 ||
        at < 0 ||
        oldValue.text.replaceRange(at, at + removed, "") != newValue.text) {
      return newValue;
    }
    var start = at;
    var end = at + removed;
    for (final range in controller.tokenRanges) {
      if (range.start < end && range.end > start) {
        if (range.start < start) start = range.start;
        if (range.end > end) end = range.end;
      }
    }
    if (end - start == removed) return newValue;
    return TextEditingValue(
      text: oldValue.text.replaceRange(start, end, ""),
      selection: TextSelection.collapsed(offset: start),
    );
  }
}

/// A token that can be picked up, shown as a chip under the pointer.
class _Draggable extends StatelessWidget {
  const _Draggable(
    this.data, {
    required this.child,
    this.behavior = HitTestBehavior.deferToChild,
  });

  final _Dragged data;
  final Widget child;
  final HitTestBehavior behavior;

  @override
  Widget build(BuildContext context) => Draggable<_Dragged>(
    data: data,
    dragAnchorStrategy: pointerDragAnchorStrategy,
    hitTestBehavior: behavior,
    feedback: _Chip(data.token),
    child: child,
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.token, {this.onTap});

  final String token;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.primary.withValues(alpha: 0.25),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        canRequestFocus: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          child: Text(
            token,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tokens and what each stands for, as a table with no lines: two pairs to a
/// row when there is room, one when there is not.
class PreferenceLegend extends StatelessWidget {
  const PreferenceLegend(this.entries, {this.onPick, super.key});

  /// Each as (token, meaning).
  final List<(String, String)> entries;

  /// Takes a token clicked; null when they can be neither clicked nor dragged.
  final ValueChanged<String>? onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meaning = theme.textTheme.bodySmall?.copyWith(color: theme.hintColor);
    return LayoutBuilder(
      builder: (context, constraints) {
        final pairs = constraints.maxWidth >= 440 ? 2 : 1;
        return Table(
          // The tokens take what they need; the meanings share the rest.
          defaultColumnWidth: const IntrinsicColumnWidth(),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: {
            for (var pair = 0; pair < pairs; pair++)
              pair * 2 + 1: const FlexColumnWidth(),
          },
          children: [
            for (var i = 0; i < entries.length; i += pairs)
              TableRow(
                children: [
                  for (var j = i; j < i + pairs; j++) ...[
                    if (j >= entries.length) ...const [
                      SizedBox(),
                      SizedBox(),
                    ] else ...[
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: 8,
                          bottom: 4,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: onPick == null
                              ? _Chip(entries[j].$1)
                              : _Draggable(
                                  _Dragged(entries[j].$1),
                                  child: _Chip(
                                    entries[j].$1,
                                    onTap: () => onPick!(entries[j].$1),
                                  ),
                                ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: 16,
                          bottom: 4,
                        ),
                        child: Text(entries[j].$2, style: meaning),
                      ),
                    ],
                  ],
                ],
              ),
          ],
        );
      },
    );
  }
}
