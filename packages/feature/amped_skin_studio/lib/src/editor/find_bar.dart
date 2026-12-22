import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The find and replace fields over an editor.
class FindBar extends StatelessWidget {
  const FindBar({
    required this.query,
    required this.replacement,
    required this.focus,
    required this.matchCase,
    required this.current,
    required this.count,
    required this.onChanged,
    required this.onMatchCase,
    required this.onStep,
    required this.onReplace,
    required this.onReplaceAll,
    required this.onClose,
    super.key,
  });

  final TextEditingController query;
  final TextEditingController replacement;
  final FocusNode focus;
  final bool matchCase;

  /// The match that is selected, from 1, or 0.
  final int current;
  final int count;

  final VoidCallback onChanged;
  final VoidCallback onMatchCase;

  /// Goes to the next match (1) or the one before (-1).
  final ValueChanged<int> onStep;
  final VoidCallback onReplace;
  final VoidCallback onReplaceAll;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
        const SingleActivator(LogicalKeyboardKey.enter, shift: true): () =>
            onStep(-1),
      },
      child: ColoredBox(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              SizedBox(
                width: 200,
                child: TextField(
                  controller: query,
                  focusNode: focus,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: l10n.skinStudioFind,
                  ),
                  onChanged: (_) => onChanged(),
                  onEditingComplete: () => onStep(1),
                ),
              ),
              Text(
                count == 0
                    ? l10n.skinStudioNoMatches
                    : l10n.skinStudioMatchCount(current, count),
                style: theme.textTheme.bodySmall,
              ),
              IconButton(
                tooltip: l10n.skinStudioMatchCase,
                isSelected: matchCase,
                icon: const Icon(Icons.text_fields, size: 16),
                onPressed: onMatchCase,
              ),
              IconButton(
                tooltip: l10n.skinStudioFindPrevious,
                icon: const Icon(Icons.keyboard_arrow_up, size: 16),
                onPressed: () => onStep(-1),
              ),
              IconButton(
                tooltip: l10n.skinStudioFindNext,
                icon: const Icon(Icons.keyboard_arrow_down, size: 16),
                onPressed: () => onStep(1),
              ),
              SizedBox(
                width: 200,
                child: TextField(
                  controller: replacement,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: l10n.skinStudioReplaceWith,
                  ),
                  onEditingComplete: onReplace,
                ),
              ),
              TextButton(
                onPressed: onReplace,
                child: Text(l10n.skinStudioReplace),
              ),
              TextButton(
                onPressed: onReplaceAll,
                child: Text(l10n.skinStudioReplaceAll),
              ),
              IconButton(
                tooltip: l10n.skinStudioClose,
                icon: const Icon(Icons.close, size: 16),
                onPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
