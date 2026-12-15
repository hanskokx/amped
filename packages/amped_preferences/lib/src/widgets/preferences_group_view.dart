import "package:material_ui/material_ui.dart";

import "../contracts/preference_group.dart";
import "../contracts/preference_item.dart";
import "item_dividers.dart";
import "preferences_widgets.dart";

/// One [PreferenceGroup] as the desktop shows it, in the style of the System
/// Tray page: the section heading and its hint over one card, and the items
/// as flat rows in it. A choice is its label over its radios, each with a
/// line of explanation, the selected one tinted; a toggle is a compact
/// checkbox row, set in when it hangs off the one before; an action is a tile.
/// Items are told apart by a divider, except the toggles, which run on, and a
/// choice's own toggle, which stays with it.
class PreferencesGroupView extends StatelessWidget {
  const PreferencesGroupView({required this.group, super.key});

  /// The group to show.
  final PreferenceGroup group;

  @override
  Widget build(BuildContext context) {
    final items = group.items;
    return PreferencesGroup(
      icon: group.icon,
      title: group.title,
      hint: group.hint,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (dividerBefore(items, i)) const Divider(height: 1),
              _ItemRow(items[i]),
            ],
          ],
        ),
      ),
    );
  }
}

/// One [PreferenceItem], as the row its kind has.
class _ItemRow extends StatelessWidget {
  const _ItemRow(this.item);

  final PreferenceItem item;

  @override
  Widget build(BuildContext context) => switch (item) {
    final PreferenceToggle item => _ToggleRow(item),
    final PreferenceChoice<Object?> item => _ChoiceColumn(item),
    final PreferenceSegmented<Object?> item => _SegmentedRow(item),
    final PreferenceAction item => ListTile(
      enabled: item.onPressed != null,
      leading: item.icon == null ? null : Icon(item.icon),
      title: Text(item.label),
      subtitle: item.subtitle == null ? null : Text(item.subtitle!),
      trailing: const Icon(Icons.chevron_right),
      onTap: item.onPressed,
    ),
  };
}

/// A [PreferenceToggle] as a compact checkbox row.
class _ToggleRow extends StatelessWidget {
  const _ToggleRow(this.toggle);

  final PreferenceToggle toggle;

  @override
  Widget build(BuildContext context) {
    final row = CheckboxListTile(
      dense: true,
      value: toggle.value,
      onChanged: toggle.onChanged == null
          ? null
          : (value) => toggle.onChanged!(value ?? false),
      secondary: toggle.icon == null ? null : Icon(toggle.icon),
      title: Text(toggle.label),
      subtitle: toggle.subtitle == null ? null : Text(toggle.subtitle!),
    );
    return toggle.indented
        ? Padding(
            padding: const EdgeInsetsDirectional.only(start: 24),
            child: row,
          )
        : row;
  }
}

/// A [PreferenceSegmented] as a row: its label at the start and the segmented
/// control at the end.
class _SegmentedRow extends StatelessWidget {
  const _SegmentedRow(this.item);

  final PreferenceSegmented<Object?> item;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    leading: item.icon == null ? null : Icon(item.icon),
    title: Text(item.label),
    subtitle: item.subtitle == null ? null : Text(item.subtitle!),
    trailing: PreferenceSegments(item),
  );
}

/// The segmented control of a [PreferenceSegmented].
class PreferenceSegments extends StatelessWidget {
  const PreferenceSegments(this.item, {this.icons = true, super.key});

  final PreferenceSegmented<Object?> item;

  /// Whether the segments carry their pictures; a phone has no room for them.
  final bool icons;

  @override
  Widget build(BuildContext context) => SegmentedButton<Object?>(
    showSelectedIcon: false,
    style: const ButtonStyle(
      visualDensity: VisualDensity.compact,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    segments: [
      for (final value in item.values)
        ButtonSegment<Object?>(
          value: value,
          icon: !icons || item.iconFor(value) == null
              ? null
              : Icon(item.iconFor(value)),
          label: Text(item.nameOf(value)),
        ),
    ],
    selected: {item.value},
    onSelectionChanged: item.canPick
        ? (picked) => item.pick(picked.first)
        : null,
  );
}

/// A [PreferenceChoice] as the desktop shows it: its label over one radio row
/// per value, with the value's explanation under its name and, when every
/// value has its own, its picture at the end.
class _ChoiceColumn extends StatelessWidget {
  const _ChoiceColumn(this.choice);

  final PreferenceChoice<Object?> choice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final icons = choice.hasOptionIcons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (choice.label.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(choice.label, style: theme.textTheme.titleSmall),
          ),
        if (choice.subtitle != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
            child: Text(
              choice.subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.hintColor,
              ),
            ),
          ),
        // Room above the first row when nothing is over it, and below the
        // last, so the chosen row's tint is clear of the card's edges.
        Padding(
          padding: EdgeInsets.only(
            top: choice.label.isEmpty && choice.subtitle == null ? 8 : 0,
            bottom: 8,
          ),
          child: RadioGroup<Object?>(
            groupValue: choice.value,
            onChanged: choice.pick,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final value in choice.values)
                  // Set in from the card's edge, so the chosen row's tint has
                  // room around it.
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: RadioListTile<Object?>(
                      value: value,
                      enabled: choice.canPick,
                      selected: value == choice.value,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      secondary: icons ? Icon(choice.iconFor(value)) : null,
                      title: Text(choice.nameOf(value)),
                      subtitle: choice.hintOf(value) == null
                          ? null
                          : Text(choice.hintOf(value)!),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
