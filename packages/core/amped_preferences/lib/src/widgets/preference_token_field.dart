import "dart:async";
import "dart:math" as math;

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart" show kTouchSlop;
import "package:flutter/rendering.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

/// A text field for a template with tokens in it. Each token is marked and
/// behaves as one character: the cursor steps over it, deleting takes all of
/// it, and it can be dragged to another place in the text. The tokens are
/// Beside the field, a button undoes the changes made, a run of typing at a
/// time. The tokens are
/// listed under the field as chips that are clicked to add at the cursor or
/// dragged to where they go.
class PreferenceTokenField extends StatefulWidget {
  const PreferenceTokenField({
    required this.value,
    required this.onChanged,
    this.legend = const [],
    this.presets = const [],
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

  /// Ready-made texts, as (name, text): a button each under the field, which
  /// fills it in one click.
  final List<(String, String)> presets;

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
  final _focus = FocusNode();
  late final _controller = _TokenController(_focus, text: widget.value);
  final _area = GlobalKey();

  /// Where each token of the text is drawn, inside [_area].
  List<(TextRange, Rect)> _spots = const [];

  /// The token held over the field: where it was lifted from, if from the
  /// text, where it would be dropped, and the line that shows there.
  ({String token, int? from, int at, Rect? line})? _hover;

  /// The text last handed to `onChanged`, or given to the field.
  late String _committed = widget.value;

  /// What it was before each change, the latest last.
  final _history = <String>[];

  /// Running while keys are typed close enough together to be one change.
  Timer? _typing;

  @override
  void initState() {
    super.initState();
    _fill();
    _controller.addListener(_redraw);
    _focus.addListener(_focused);
  }

  void _focused() {
    if (_focus.hasFocus && widget.onChanged != null) _fill();
    _redraw();
  }

  /// Puts the fallback in an empty field, as it is what an empty one means.
  bool _fill() {
    final fallback = widget.fallback;
    if (_controller.text.isNotEmpty || fallback == null) return false;
    _controller.value = TextEditingValue(
      text: fallback,
      // No cursor until the field is in use.
      selection: TextSelection.collapsed(
        offset: _focus.hasFocus ? fallback.length : -1,
      ),
    );
    return true;
  }

  @override
  void didUpdateWidget(PreferenceTokenField old) {
    super.didUpdateWidget(old);
    // A value from elsewhere: what there was to undo is not about it.
    if (widget.value != old.value && widget.value != _committed) {
      _committed = widget.value;
      _history.clear();
    }
    // Only a new value: one that is merely behind what was typed stays out.
    // An empty one is shown as the fallback it stands for.
    final shown = widget.value.isEmpty ? widget.fallback ?? "" : widget.value;
    if (widget.value != old.value &&
        shown != _controller.text &&
        !_focus.hasFocus) {
      _controller.text = shown;
    }
  }

  @override
  void dispose() {
    _typing?.cancel();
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
        for (final box in _lines(editable, range))
          (range, _marked(editable, area, box)),
    ];
    if (!listEquals(spots, _spots)) setState(() => _spots = spots);
  }

  /// The box of the token at [range] on each line it is on, without the gap
  /// after its last character.
  List<Rect> _lines(RenderEditable editable, TextRange range) {
    final lines = <Rect>[];
    for (final box in editable.getBoxesForSelection(
      TextSelection(baseOffset: range.start, extentOffset: range.end),
    )) {
      final rect = box.toRect();
      if (lines.isNotEmpty && lines.last.center.dy == rect.center.dy) {
        lines.last = lines.last.expandToInclude(rect);
      } else {
        lines.add(rect);
      }
    }
    final braced = range.textInside(_controller.text).endsWith("}");
    if (braced && lines.isNotEmpty) {
      final last = lines.last;
      const padding = _TokenController.padding;
      lines.last = Rect.fromLTRB(
        last.left,
        last.top,
        math.max(
          last.left,
          last.right - (_TokenController.gap - padding),
        ),
        last.bottom,
      );
      // Out into the gap ahead of the token.
      final first = lines.first;
      lines.first = Rect.fromLTRB(
        first.left - padding,
        first.top,
        first.right,
        first.bottom,
      );
    }
    return lines;
  }

  /// Where the mark of the token drawn in [box] goes, inside [area]: as wide
  /// as the token, and as high as its line, so the smaller text has room.
  Rect _marked(RenderEditable editable, RenderBox area, Rect text) {
    final height = editable.preferredLineHeight;
    final line = Rect.fromCenter(
      center: text.center,
      width: text.width,
      height: height,
    );
    return area.globalToLocal(editable.localToGlobal(line.topLeft)) & line.size;
  }

  /// Where the pointer went down on a token.
  Offset? _down;

  /// Selects the token at [range] after a click on it. A press that moved was
  /// a drag, which takes the token elsewhere.
  void _picked(TextRange range, PointerUpEvent event) {
    final down = _down;
    _down = null;
    if (down == null || (event.position - down).distance > kTouchSlop) return;
    // After the field has placed its own cursor for the same click.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || range.end > _controller.text.length) return;
      _focus.requestFocus();
      _controller.selection = TextSelection(
        baseOffset: range.start,
        extentOffset: range.end,
      );
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _put(String text, int cursor) {
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: cursor),
    );
    _typing?.cancel();
    _typing = null;
    _commit(text);
  }

  /// Hands [text] on, keeping what it replaces to go back to.
  void _commit(String text, {bool remember = true}) {
    if (remember && text != _committed) _history.add(_committed);
    setState(() => _committed = text);
    widget.onChanged?.call(text);
  }

  void _typed(String text) {
    final sameRun = _typing != null;
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 800), () => _typing = null);
    _commit(text, remember: !sameRun);
  }

  /// Shows [value] and hands it on. An empty one stands for the fallback,
  /// which is filled in to be seen.
  void _restore(String value, {bool remember = false}) {
    _typing?.cancel();
    _typing = null;
    final text = value.isEmpty ? widget.fallback ?? "" : value;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: _focus.hasFocus ? text.length : -1,
      ),
    );
    _commit(value, remember: remember);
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

  /// Marks where the token held at [details] would be dropped. The text holds
  /// still meanwhile.
  void _follow(DragTargetDetails<_Dragged> details) {
    final editable = _editable;
    final area = _area.currentContext?.findRenderObject() as RenderBox?;
    if (editable == null || area == null || widget.onChanged == null) return;
    final _Dragged(:token, :from) = details.data;
    final point = editable.globalToLocal(details.offset);
    final half = editable.preferredLineHeight / 2;
    Offset spot(int at) =>
        editable.getLocalRectForCaret(TextPosition(offset: at)).centerLeft;
    // The nearest line, then the nearest place on it.
    double far(int at) {
      final to = spot(at);
      return (to.dy - point.dy).abs() * 1000 + (to.dx - point.dx).abs();
    }

    final at = _places(_controller.text).reduce(
      (a, b) => far(a) <= far(b) ? a : b,
    );
    // Back where it was lifted from, there is nothing to show.
    final home = from != null && at >= from && at <= from + token.length;
    Rect? line;
    if (!home) {
      var to = spot(at);
      // Beside a token, the caret is past the room made there: the line goes
      // in the middle of it.
      final beside = _controller.tokenRanges.any(
        (range) => at == range.start || at == range.end,
      );
      if (beside && at > 0) to = to.translate(-_TokenController.gap / 2, 0);
      final centre = area.globalToLocal(editable.localToGlobal(to));
      line = Rect.fromCenter(center: centre, width: 2, height: half * 2);
    }
    final hover = (token: token, from: from, at: at, line: line);
    if (hover != _hover) {
      setState(() => _hover = hover);
      _controller
        ..lifted = from
        ..refresh();
    }
  }

  /// Where a token may be dropped into [text]: its two ends, either side of a
  /// token, and after anything that is not a letter or a digit.
  Iterable<int> _places(String text) sync* {
    final ranges = _controller.tokenRanges;
    final word = RegExp(r"[\p{L}\p{N}]", unicode: true);
    for (var at = 0; at <= text.length; at++) {
      if (ranges.any((range) => at > range.start && at < range.end)) continue;
      if (at == 0 ||
          at == text.length ||
          ranges.any((range) => at == range.start || at == range.end) ||
          !word.hasMatch(text[at - 1])) {
        yield at;
      }
    }
  }

  /// Ends the hover, dropping the token where its line is if asked to.
  void _release({required bool drop}) {
    final hover = _hover;
    if (hover == null) return;
    setState(() => _hover = null);
    _controller
      ..lifted = null
      ..refresh();
    final (:token, :from, :at, :line) = hover;
    if (!drop || line == null) return;
    var text = _controller.text;
    var to = at;
    if (from != null) {
      text = text.replaceRange(from, from + token.length, "");
      if (at > from) to -= token.length;
    }
    _put(text.replaceRange(to, to, token), to + token.length);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = widget.onChanged != null;
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        lookupAppLocalizations(const Locale("en"));
    _controller.tokens = [for (final (token, _) in widget.legend) token];
    final picked = _focus.hasFocus
        ? _controller.tokenRanges
              .where(
                (range) =>
                    range.start == _controller.selection.start &&
                    range.end == _controller.selection.end,
              )
              .firstOrNull
        : null;
    // Clicking a chip is part of editing: the field keeps its cursor.
    return TextFieldTapRegion(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: LayoutBuilder(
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
                          onMove: _follow,
                          onLeave: (_) => _release(drop: false),
                          onAcceptWithDetails: (details) {
                            _follow(details);
                            _release(drop: true);
                          },
                          builder: (context, _, _) =>
                              PlatformTextSelectionTheme(
                                // One token selected is shown by its mark alone: the
                                // highlight would reach into the gap after it.
                                data: TextSelectionTheme.of(context).copyWith(
                                  selectionColor: picked == null
                                      ? null
                                      : Colors.transparent,
                                ),
                                child: PlatformTextField(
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
                                    FilteringTextInputFormatter
                                        .singleLineFormatter,
                                  ],
                                  onChanged: enabled ? _typed : null,
                                  decoration: widget.decoration,
                                ),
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
                                      alpha: range.start == _controller.lifted
                                          ? 0.08
                                          : range == picked
                                          ? 0.5
                                          : 0.22,
                                    ),
                                    border: Border.all(
                                      color: theme.colorScheme.primary
                                          .withValues(
                                            alpha:
                                                range.start ==
                                                    _controller.lifted
                                                ? 0.4
                                                : 1,
                                          ),
                                    ),
                                    // Round-ended, as the tokens listed below are.
                                    borderRadius: BorderRadius.circular(100),
                                  ),
                                ),
                              ),
                            ),
                        if (_hover?.line case final line?)
                          Positioned.fromRect(
                            key: const ValueKey("token-drop-line"),
                            rect: line,
                            // Or it would be what the pointer is over.
                            child: IgnorePointer(
                              child: ColoredBox(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        if (enabled)
                          for (final (range, rect) in _spots)
                            if (range.end <= _controller.text.length)
                              Positioned.fromRect(
                                rect: rect,
                                child: Listener(
                                  behavior: HitTestBehavior.translucent,
                                  onPointerDown: (event) =>
                                      _down = event.position,
                                  onPointerUp: (event) => _picked(range, event),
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
                              ),
                      ],
                    );
                  },
                ),
              ),
              if (enabled) ...[
                PlatformIconButton(
                  onPressed: _history.isEmpty
                      ? null
                      : () => _restore(_history.removeLast()),
                  icon: const PlatformGlyph(Icons.undo, size: 18),
                  tooltip: l10n.undo,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ],
          ),
          if (enabled && widget.presets.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (name, text) in widget.presets)
                    // The one the field holds now is checked.
                    if (text ==
                        (_committed.isEmpty ? widget.fallback : _committed))
                      PlatformOutlinedButton.icon(
                        onPressed: () {},
                        icon: const PlatformGlyph(Icons.check, size: 16),
                        label: Text(name),
                      )
                    else
                      PlatformOutlinedButton(
                        onPressed: () => _restore(
                          text == widget.fallback ? "" : text,
                          remember: true,
                        ),
                        child: Text(name),
                      ),
                ],
              ),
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
  _TokenController(this.focus, {super.text});

  /// The field's: a selection is only shown, braces and all, while it has it.
  final FocusNode focus;

  List<String> tokens = const [];

  /// Where the token being dragged out of the text starts, shown faintly.
  int? lifted;

  /// Draws the text again, when only its look changed.
  void refresh() => notifyListeners();

  /// How far a token's mark reaches past its text on either side.
  static const double padding = 4;

  /// The room made beside a token's text, on either side: the mark's padding
  /// and what is left clear beyond it.
  static const double gap = padding + 5;
  static const _gap = TextStyle(letterSpacing: gap);

  /// Draws each token smaller than the text around it, with [gap] ahead of
  /// its mark and after it, so that it has room inside and out. A token's braces
  /// are seen only while it is selected: otherwise their width is the mark's
  /// padding.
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
    final picked = focus.hasFocus && !selection.isCollapsed ? selection : null;
    final spans = <TextSpan>[];
    var from = 0;
    for (final range in ranges) {
      if (range.start > from) {
        final between = text.substring(from, range.start);
        final last =
            between.length - String.fromCharCode(between.runes.last).length;
        if (last > 0) spans.add(TextSpan(text: between.substring(0, last)));
        spans.add(TextSpan(text: between.substring(last), style: _gap));
      }
      final whole = range.textInside(text);
      final shrunk = token.copyWith(
        fontSize: size,
        color: range.start == lifted
            ? style?.color?.withValues(alpha: 0.4)
            : null,
      );
      final braces =
          picked != null && picked.start < range.end && picked.end > range.start
          ? null
          : hidden;
      spans.add(
        whole.startsWith("{") && whole.endsWith("}")
            ? TextSpan(
                style: shrunk,
                children: [
                  TextSpan(text: "{", style: braces),
                  TextSpan(text: whole.substring(1, whole.length - 1)),
                  TextSpan(
                    text: "}",
                    style: const TextStyle(letterSpacing: gap).merge(braces),
                  ),
                ],
              )
            : TextSpan(text: whole, style: shrunk),
      );
      from = range.end;
    }
    if (from < text.length) {
      spans.add(TextSpan(text: text.substring(from)));
    }
    return TextSpan(style: style, children: spans);
  }

  List<TextRange> rangesIn(String text) => [
    if (tokens.isNotEmpty)
      for (final match in RegExp(
        tokens.map(RegExp.escape).join("|"),
      ).allMatches(text))
        TextRange(start: match.start, end: match.end),
  ];

  List<TextRange> get tokenRanges => rangesIn(text);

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
    feedback: Transform.translate(
      offset: const Offset(8, 18),
      child: _Chip(data.token),
    ),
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
    return PlatformMaterial(
      color: theme.colorScheme.primary.withValues(alpha: 0.25),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: PlatformInkWell(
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
