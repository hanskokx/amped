import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/preference_item.dart";

/// A [PreferenceSelect]: its label, the drop-down, and the order's arrow.
class PreferenceSelectRow extends StatelessWidget {
  const PreferenceSelectRow(this.item, {super.key});

  final PreferenceSelect<Object?> item;

  /// Below this width the drop-down goes under its label, not beside it.
  static const double _sideBySide = 480;

  /// The drop-down's width beside its label: they line up down the page.
  static const double _width = 260;

  @override
  Widget build(BuildContext context) {
    final ascending = item.ascending;
    final icon = item.icon;
    final label = Row(
      children: [
        if (icon != null)
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: PlatformGlyph(icon),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.label),
              if (item.subtitle case final subtitle?)
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
    // By its place in the list, as a value may be null.
    final menu = PlatformDropdownButton<int>(
      key: ValueKey(("select", item.id)),
      isExpanded: true,
      value: item.values.indexOf(item.value),
      items: [
        for (final (index, value) in item.values.indexed)
          PlatformDropdownMenuItem(
            value: index,
            // Material sets a drop-down's words larger than the rows'.
            child: Text(
              item.nameOf(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
      ],
      onChanged: item.canPick
          ? (index) {
              if (index != null) item.pick(item.values[index]);
            }
          : null,
    );
    final order = ascending == null
        ? null
        : PlatformIconButton(
            key: ValueKey(("order", item.id)),
            tooltip: ascending ? item.ascendingLabel : item.descendingLabel,
            icon: PlatformGlyph(
              ascending ? Icons.arrow_upward : Icons.arrow_downward,
            ),
            onPressed: item.onAscending == null
                ? null
                : () => item.onAscending!(!ascending),
          );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= _sideBySide;
          final controls = Row(
            spacing: 8,
            children: [
              if (wide)
                SizedBox(width: _width, child: menu)
              else
                Expanded(child: menu),
              // A row without an arrow keeps its place, to stay in line.
              order ?? const SizedBox(width: 48),
            ],
          );
          return wide
              ? Row(
                  spacing: 8,
                  children: [
                    Expanded(child: label),
                    SizedBox(width: _width + 56, child: controls),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [label, controls],
                );
        },
      ),
    );
  }
}
