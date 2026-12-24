import "package:amped_studio_ui/amped_studio_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "strings.dart";

/// The find and replace fields over an editor.
class FindBar extends StatelessWidget {
  const FindBar({
    required this.strings,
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

  final CodeEditorStrings strings;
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
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): onClose,
      const SingleActivator(LogicalKeyboardKey.enter, shift: true): () =>
          onStep(-1),
    },
    child: ColoredBox(
      color: AmpedColors.background,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            SizedBox(
              width: 200,
              child: AmpedTextField(
                controller: query,
                focusNode: focus,
                semanticLabel: strings.find,
                onChanged: (_) => onChanged(),
                // Submitting a field gives up its focus, which stays here.
                onSubmitted: (_) {
                  onStep(1);
                  focus.requestFocus();
                },
              ),
            ),
            Text(
              count == 0
                  ? strings.noMatches
                  : strings.matchCount(current, count),
              style: AmpedText.button.copyWith(color: AmpedColors.muted),
            ),
            StudioButton(
              label: strings.matchCase,
              compact: true,
              pressed: matchCase,
              onPressed: onMatchCase,
            ),
            StudioButton(
              label: strings.previousMatch,
              compact: true,
              onPressed: () => onStep(-1),
            ),
            StudioButton(
              label: strings.nextMatch,
              compact: true,
              onPressed: () => onStep(1),
            ),
            SizedBox(
              width: 200,
              child: AmpedTextField(
                controller: replacement,
                semanticLabel: strings.replaceWith,
                onSubmitted: (_) => onReplace(),
              ),
            ),
            StudioButton(
              label: strings.replace,
              compact: true,
              onPressed: onReplace,
            ),
            StudioButton(
              label: strings.replaceAll,
              compact: true,
              onPressed: onReplaceAll,
            ),
            StudioButton(
              label: strings.close,
              icon: StudioIcon.close,
              iconOnly: true,
              compact: true,
              onPressed: onClose,
            ),
          ],
        ),
      ),
    ),
  );
}
