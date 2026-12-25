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
            builder: (context, state) => StudioTabLabel(
              label: label,
              chosen: i == selected,
              lit: state.hovered || state.focused,
            ),
          ),
        ),
    ],
  );
}

/// How one tab of [StudioTabs] looks, for a tab that something else presses,
/// such as a dockable panel's.
class StudioTabLabel extends StatelessWidget {
  const StudioTabLabel({
    required this.label,
    required this.chosen,
    this.lit = false,
    super.key,
  });

  final String label;
  final bool chosen;

  /// Whether it is pointed at or has the focus.
  final bool lit;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: lit ? context.amped.controlHover : null,
      border: Border(
        bottom: BorderSide(
          width: 2,
          color: chosen ? context.amped.accentSoft : context.amped.line,
        ),
      ),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AmpedText.button.copyWith(
        fontSize: 12.8,
        color: chosen ? context.amped.text : context.amped.muted,
      ),
    ),
  );
}
