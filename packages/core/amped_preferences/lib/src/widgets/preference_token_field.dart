import "package:flutter/foundation.dart";
import "package:flutter/rendering.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

/// A text field for a template with tokens in it. The tokens are marked, can
/// be dragged to another place in the text, and are listed under the field as
/// chips that are clicked to add at the cursor or dragged to where they go.
class PreferenceTokenField extends StatefulWidget {
  const PreferenceTokenField({
    required this.value,
    required this.onChanged,
    this.legend = const [],
    this.decoration = const InputDecoration(),
    this.note,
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
            area.globalToLocal(editable.localToGlobal(box.toRect().topLeft)) &
                box.toRect().size,
          ),
    ];
    if (!listEquals(spots, _spots)) setState(() => _spots = spots);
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
    final text = _controller.text;
    final selection = _controller.selection;
    final start = selection.isValid ? _clear(selection.start) : text.length;
    final end = selection.isValid ? _clear(selection.end) : text.length;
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
    _controller
      ..tokens = [for (final (token, _) in widget.legend) token]
      ..mark = theme.colorScheme.primary.withValues(alpha: 0.25);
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
                    onWillAcceptWithDetails: (_) => enabled,
                    onAcceptWithDetails: _drop,
                    builder: (context, _, _) => TextField(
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
                        FilteringTextInputFormatter.singleLineFormatter,
                      ],
                      onChanged: widget.onChanged,
                      decoration: widget.decoration,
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

/// Marks the tokens in the text.
class _TokenController extends TextEditingController {
  _TokenController({super.text});

  List<String> tokens = const [];
  Color? mark;

  Iterable<RegExpMatch> get _matches => tokens.isEmpty
      ? const []
      : RegExp(tokens.map(RegExp.escape).join("|")).allMatches(text);

  List<TextRange> get tokenRanges => [
    for (final match in _matches) TextRange(start: match.start, end: match.end),
  ];

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    required bool withComposing,
    TextStyle? style,
  }) {
    var last = 0;
    return TextSpan(
      style: style,
      children: [
        for (final match in _matches) ...[
          TextSpan(text: text.substring(last, match.start)),
          TextSpan(
            text: text.substring(match.start, last = match.end),
            style: TextStyle(backgroundColor: mark),
          ),
        ],
        TextSpan(text: text.substring(last)),
      ],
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
