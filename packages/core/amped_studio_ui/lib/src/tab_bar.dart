import "package:amped_theme/amped_theme.dart";
import "package:flutter/widgets.dart";

import "pressable.dart";

/// Tabs that pick which of several things is shown: labels on a line, the
/// chosen one underlined. They wrap where they have no room.
class StudioTabs extends StatelessWidget {
  const StudioTabs({
    required this.labels,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<String> labels;

  /// The chosen tab; null when none is.
  final int? selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    children: [
      for (final (i, label) in labels.indexed)
        Semantics(
          selected: i == selected,
          child: Pressable(
            onPressed: () => onSelected(i),
            builder: (context, state) {
              final chosen = i == selected;
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: state.hovered || state.focused
                      ? AmpedColors.controlHover
                      : null,
                  border: Border(
                    bottom: BorderSide(
                      width: 2,
                      color: chosen ? AmpedColors.accentSoft : AmpedColors.line,
                    ),
                  ),
                ),
                child: Text(
                  label,
                  style: AmpedText.button.copyWith(
                    fontSize: 12.8,
                    color: chosen ? AmpedColors.text : AmpedColors.muted,
                  ),
                ),
              );
            },
          ),
        ),
    ],
  );
}
