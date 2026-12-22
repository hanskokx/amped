import "dart:math";

import "package:amped_maki/amped_maki_core.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "maki_code_controller.dart";

const String _indent = "  ";

/// Keeps the indentation of the line before when a new line is made, and adds
/// a step after a `{`.
class _AutoIndent extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final caret = newValue.selection.baseOffset;
    if (!newValue.selection.isCollapsed ||
        newValue.text.length != oldValue.text.length + 1 ||
        caret < 1 ||
        newValue.text[caret - 1] != "\n") {
      return newValue;
    }
    final before = newValue.text.substring(0, caret - 1);
    final lineStart = before.lastIndexOf("\n") + 1;
    final line = before.substring(lineStart);
    final lead = RegExp(r"^[ \t]*").firstMatch(line)![0]!;
    final extra = line.trimRight().endsWith("{") ? _indent : "";
    final text =
        newValue.text.substring(0, caret) +
        lead +
        extra +
        newValue.text.substring(caret);
    final at = caret + lead.length + extra.length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: at),
    );
  }
}

/// A request to put the caret at a line and column (both from 1).
class EditorReveal {
  const EditorReveal(this.path, this.line, this.column);

  final String path;
  final int line;
  final int column;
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

  @override
  State<MakiCodeEditor> createState() => _MakiCodeEditorState();
}

class _MakiCodeEditorState extends State<MakiCodeEditor> {
  late final MakiCodeController _controller = MakiCodeController(
    text: widget.text,
  );
  final FocusNode _focus = FocusNode();
  final ScrollController _vertical = ScrollController();
  final ScrollController _horizontal = ScrollController();

  List<MakiCompletion> _completions = const [];
  int _selected = 0;
  // Where the word being completed starts.
  int _wordStart = 0;

  @override
  void initState() {
    super.initState();
    _controller.problems = widget.problems;
    _controller.highlight = widget.isScript;
    _controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(MakiCodeEditor old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      _controller.value = TextEditingValue(text: widget.text);
      _completions = const [];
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
    final reveal = widget.reveal;
    if (reveal != null &&
        !identical(reveal, old.reveal) &&
        reveal.path == widget.path) {
      final at = _controller.offsetOf(reveal.line, reveal.column);
      if (at != null) {
        _controller.selection = TextSelection.collapsed(offset: at);
        _focus.requestFocus();
      }
    }
  }

  String _lastText = "";

  void _changed() {
    if (_controller.text == _lastText) return;
    final typed = _lastText.length < _controller.text.length;
    _lastText = _controller.text;
    widget.onChanged(_controller.text);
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
    final text = _controller.text;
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

  void _accept(MakiCompletion completion) {
    final offset = _controller.selection.baseOffset;
    final text = _controller.text;
    final updated =
        text.substring(0, _wordStart) +
        completion.insertText +
        text.substring(offset);
    final at = _wordStart + completion.insertText.length;
    _controller.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: at),
    );
    _hide();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || _completions.isEmpty) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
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
    _controller.dispose();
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
          control: true,
          shift: true,
        ): () =>
            widget.onFormat?.call(),
        const SingleActivator(
          LogicalKeyboardKey.keyF,
          meta: true,
          shift: true,
        ): () =>
            widget.onFormat?.call(),
        const SingleActivator(LogicalKeyboardKey.space, control: true): () =>
            _complete(force: true),
      },
      child: Semantics(
        label: l10n.skinStudioEditor,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = max(
                    constraints.maxWidth - 56,
                    longest * charWidth + 48,
                  );
                  return Scrollbar(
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
                              lines: lines,
                              style: style,
                              breakpoints: widget.breakpoints,
                              currentLine: widget.currentLine,
                              onTap: widget.onToggleBreakpoint,
                            ),
                            SizedBox(
                              width: width,
                              child: Focus(
                                onKeyEvent: _key,
                                child: TextField(
                                  controller: _controller,
                                  focusNode: _focus,
                                  maxLines: null,
                                  style: style,
                                  cursorColor: theme.colorScheme.primary,
                                  inputFormatters: [_AutoIndent()],
                                  keyboardType: TextInputType.multiline,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  decoration: const InputDecoration(
                                    isCollapsed: true,
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.fromLTRB(
                                      8,
                                      0,
                                      8,
                                      0,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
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

/// The line numbers, with the breakpoints and the line a script is stopped
/// at.
class _Gutter extends StatelessWidget {
  const _Gutter({
    required this.lines,
    required this.style,
    required this.breakpoints,
    required this.currentLine,
    required this.onTap,
  });

  final int lines;
  final TextStyle style;
  final Set<int> breakpoints;
  final int? currentLine;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.4);
    final height = (TextPainter(
      text: TextSpan(text: "1", style: style),
      textDirection: TextDirection.ltr,
    )..layout()).preferredLineHeight;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (tap) {
        final line = (tap.localPosition.dy / height).floor() + 1;
        if (line >= 1 && line <= lines) onTap?.call(line);
      },
      child: SizedBox(
        width: 48,
        child: Stack(
          children: [
            if (currentLine != null)
              Positioned(
                top: (currentLine! - 1) * height,
                left: 0,
                right: 0,
                height: height,
                child: ColoredBox(
                  color: theme.colorScheme.tertiary.withValues(alpha: 0.35),
                ),
              ),
            for (final line in breakpoints)
              Positioned(
                top: (line - 1) * height + (height - 8) / 2,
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
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Align(
                alignment: Alignment.topRight,
                child: Text(
                  [for (var i = 1; i <= lines; i++) "$i"].join("\n"),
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
