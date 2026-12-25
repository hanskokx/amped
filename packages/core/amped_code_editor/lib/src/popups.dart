import "dart:math";

import "package:amped_shared_ui/design.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "assist.dart";
import "strings.dart";

/// What is said about a name pointed at: what it is as code, what it is for,
/// and where it is from.
class HoverCard extends StatelessWidget {
  const HoverCard({required this.hover, super.key});

  final CodeHover hover;

  @override
  Widget build(BuildContext context) {
    final code = hover.code;
    final spans = <TextSpan>[];
    var at = 0;
    for (final span in hover.language.highlight(code)) {
      final color = context.amped.syntax[span.kind];
      spans
        ..add(TextSpan(text: code.substring(at, span.start)))
        ..add(
          TextSpan(
            text: code.substring(span.start, span.end),
            style: color == null ? null : TextStyle(color: color),
          ),
        );
      at = span.end;
    }
    spans.add(TextSpan(text: code.substring(at)));
    return IgnorePointer(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: context.amped.background,
          border: Border.all(color: context.amped.line),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            if (code.isNotEmpty)
              Text.rich(
                TextSpan(children: spans),
                style: AmpedText.button.copyWith(
                  fontFamily: "monospace",
                  color: context.amped.text,
                ),
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
              ),
            if (hover.docs.isNotEmpty)
              Text(
                hover.docs,
                style: AmpedText.button.copyWith(color: context.amped.text),
                maxLines: 14,
                overflow: TextOverflow.ellipsis,
              ),
            if (hover.footnote.isNotEmpty)
              Text(
                hover.footnote,
                style: AmpedText.button.copyWith(color: context.amped.muted),
              ),
          ],
        ),
      ),
    );
  }
}

/// The parameters of the call being written, the one the caret is at in bold,
/// with what the call is for.
class SignatureHint extends StatelessWidget {
  const SignatureHint({
    required this.signature,
    required this.label,
    super.key,
  });

  final CodeSignature signature;

  /// The name of the hint, for assistive technology.
  final String label;

  @override
  Widget build(BuildContext context) {
    final written = signature.label;
    final parameters = signature.parameters;
    // Where the parameter at the caret is written in the label.
    var start = -1;
    var from = written.indexOf("(") + 1;
    for (var i = 0; i < parameters.length && i <= signature.active; i++) {
      start = written.indexOf(parameters[i], from);
      if (start < 0) break;
      from = start + parameters[i].length;
    }
    final marked = signature.active < parameters.length && start >= 0;
    final description = signature.description;
    return Semantics(
      label: label,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: context.amped.background,
          border: Border(top: BorderSide(color: context.amped.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  if (!marked)
                    TextSpan(text: written)
                  else ...[
                    TextSpan(text: written.substring(0, start)),
                    TextSpan(
                      text: parameters[signature.active],
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: context.amped.hot,
                      ),
                    ),
                    TextSpan(
                      text: written.substring(
                        start + parameters[signature.active].length,
                      ),
                    ),
                  ],
                ],
              ),
              style: AmpedText.button.copyWith(color: context.amped.text),
            ),
            if (description != null)
              Text(
                description,
                style: AmpedText.button.copyWith(color: context.amped.text),
              ),
          ],
        ),
      ),
    );
  }
}

/// The list of completions under the editor.
class Suggestions extends StatelessWidget {
  const Suggestions({
    required this.completions,
    required this.selected,
    required this.onPick,
    required this.label,
    super.key,
  });

  final List<CodeCompletion> completions;
  final int selected;
  final ValueChanged<CodeCompletion> onPick;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Container(
      constraints: BoxConstraints(
        maxHeight: min(160, completions.length * 24.0 + 1),
      ),
      decoration: BoxDecoration(
        color: context.amped.background,
        border: Border(top: BorderSide(color: context.amped.line)),
      ),
      child: ListView.builder(
        itemCount: completions.length,
        itemExtent: 24,
        itemBuilder: (context, i) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onPick(completions[i]),
          child: Container(
            color: i == selected ? context.amped.selection : null,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Text(
                  completions[i].label,
                  style: AmpedText.button.copyWith(
                    color: context.amped.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    completions[i].detail,
                    overflow: TextOverflow.ellipsis,
                    style: AmpedText.button.copyWith(
                      color: context.amped.muted,
                    ),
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

/// What can be done with the name at [offset] of a text: those of rename, go to
/// definition and find references the editor around it can do.
List<StudioMenuEntry<VoidCallback>> nameActions(
  CodeAssist assist,
  CodeEditorStrings strings,
  int offset,
) => [
  for (final (label, run, can) in [
    (
      strings.rename,
      assist.rename,
      assist.canRename?.call(offset) ?? true,
    ),
    (strings.goToDefinition, assist.goToDefinition, true),
    (strings.findReferences, assist.findReferences, true),
  ])
    if (label != null && run != null)
      StudioMenuEntry(value: () => run(offset), label: label, enabled: can),
];

/// The menu of a right click: cut, copy, paste and select all, the ones that do
/// nothing here dimmed.
class CodeContextMenu extends StatelessWidget {
  const CodeContextMenu({
    required this.state,
    required this.focus,
    required this.strings,
    this.assist = const CodeAssist(),
    super.key,
  });

  /// What can be done with the name at the caret.
  final CodeAssist assist;

  final EditableTextState state;
  final FocusNode focus;
  final CodeEditorStrings strings;

  @override
  Widget build(BuildContext context) {
    final labels = {
      ContextMenuButtonType.cut: strings.cut,
      ContextMenuButtonType.copy: strings.copy,
      ContextMenuButtonType.paste: strings.paste,
      ContextMenuButtonType.selectAll: strings.selectAll,
    };
    const icons = {
      ContextMenuButtonType.cut: StudioIcon.cut,
      ContextMenuButtonType.copy: StudioIcon.copy,
      ContextMenuButtonType.paste: StudioIcon.paste,
      ContextMenuButtonType.selectAll: StudioIcon.selectAll,
    };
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
    final at = value.selection.start;
    final entries = <StudioMenuEntry<ContextMenuButtonItem>>[
      for (final each
          in at < 0
              ? const <StudioMenuEntry<VoidCallback>>[]
              : nameActions(assist, strings, at))
        StudioMenuEntry(
          value: ContextMenuButtonItem(onPressed: each.value),
          label: each.label,
          enabled: each.enabled,
        ),
    ];
    if (entries.isNotEmpty) entries.add(const StudioMenuEntry.separator());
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
