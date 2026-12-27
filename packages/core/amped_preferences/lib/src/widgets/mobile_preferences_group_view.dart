import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/preference_group.dart";
import "../contracts/preference_item.dart";
import "item_dividers.dart";
import "preferences_group_view.dart"
    show
        PreferenceSegments,
        PreferenceStopSlider,
        PreferenceSwatchRow,
        PreferenceTextField;
import "select_row.dart";
import "theme_modes_row.dart";

/// One [PreferenceGroup] as the phone shows it: the section heading over a
/// card of the group's items — switches, radios or actions — in Material's
/// own tiles. The same group data the desktop renders, shown its own way.
///
/// A long group's heading folds the card away and brings it back, so a long
/// page can be shortened to the sections that matter. A short group has
/// nothing worth folding, and its heading is plain.
class MobilePreferencesGroupView extends StatefulWidget {
  const MobilePreferencesGroupView({required this.group, super.key});

  /// The group to show.
  final PreferenceGroup group;

  @override
  State<MobilePreferencesGroupView> createState() =>
      _MobilePreferencesGroupViewState();
}

class _MobilePreferencesGroupViewState
    extends State<MobilePreferencesGroupView> {
  /// How many rows a group has before it is worth folding.
  static const _longGroup = 5;

  bool _open = true;

  /// Whether the group is long enough to fold: its switches, actions and
  /// radios, counted as the rows they are.
  bool get _foldable =>
      widget.group.items.fold<int>(
        0,
        (rows, item) =>
            rows + (item is PreferenceChoice<Object?> ? item.values.length : 1),
      ) >=
      _longGroup;

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    return SizeChangedLayoutNotifier(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Room above, to set the section off from the one before. It is
          // outside the button, so the button's highlight is the heading's.
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: !_foldable
                ? PrefsHeading(
                    icon: group.icon,
                    text: group.title,
                    hint: group.hint,
                    section: true,
                    spaceAbove: false,
                  )
                : Semantics(
                    button: true,
                    expanded: _open,
                    // The highlight reaches 8 px past the heading on each side, so
                    // the heading itself lines up with the card under it.
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          left: -8,
                          right: -8,
                          child: PlatformMaterial(
                            type: MaterialType.transparency,
                            child: PlatformInkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => setState(() => _open = !_open),
                            ),
                          ),
                        ),
                        IgnorePointer(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: PrefsHeading(
                                  icon: group.icon,
                                  text: group.title,
                                  hint: group.hint,
                                  section: true,
                                  spaceAbove: false,
                                  // What a tap does: fold it, or unfold it.
                                  trailing: PlatformGlyph(
                                    _open
                                        ? Icons.unfold_less
                                        : Icons.unfold_more,
                                    size: 20,
                                    color: Theme.of(context).hintColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: _open || !_foldable
                ? PlatformCard(
                    margin: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (index, item) in group.items.indexed) ...[
                          // A line between one item and the next.
                          if (dividerBefore(
                            group.items,
                            index,
                            togglesRunOn: false,
                          ))
                            const PlatformDivider(
                              height: 1,
                              indent: 16,
                              endIndent: 16,
                            ),
                          switch (item) {
                            final PreferenceToggle item => Padding(
                              padding: EdgeInsetsDirectional.only(
                                start: item.indented ? 16 : 0,
                              ),
                              child: PlatformSwitchListTile(
                                title: Text(item.label),
                                subtitle: item.subtitle == null
                                    ? null
                                    : Text(item.subtitle!),
                                value: item.value,
                                onChanged: item.onChanged,
                              ),
                            ),
                            final PreferenceChoice<Object?> item =>
                              _MobileChoice(item),
                            final PreferenceSegmented<Object?> item => Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              // A phone is too narrow for the control beside
                              // its label, so it goes under it.
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.label),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    width: double.infinity,
                                    child: PreferenceSegments(
                                      item,
                                      icons: false,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            final PreferenceSelect<Object?> item =>
                              PreferenceSelectRow(item),
                            final PreferenceSlider item => PreferenceStopSlider(
                              item,
                            ),
                            final PreferenceText item => PreferenceTextField(
                              item,
                              key: Key(item.id),
                            ),
                            final PreferenceSwatches item =>
                              PreferenceSwatchRow(item),
                            final PreferenceThemeModes item =>
                              PreferenceThemeModesRow(item),
                            final PreferenceCustom item => Builder(
                              builder: item.builder,
                            ),
                            final PreferenceAction item => PlatformListTile(
                              enabled: item.onPressed != null,
                              title: Text(item.label),
                              subtitle: item.subtitle == null
                                  ? null
                                  : Text(item.subtitle!),
                              trailing: const PlatformGlyph(
                                Icons.chevron_right,
                              ),
                              onTap: item.onPressed,
                            ),
                          },
                        ],
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// A [PreferenceChoice] as the phone shows it: its label over one radio per
/// value.
class _MobileChoice extends StatelessWidget {
  const _MobileChoice(this.choice);

  final PreferenceChoice<Object?> choice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (choice.label.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(choice.label, style: theme.textTheme.bodyMedium),
          ),
        if (choice.subtitle != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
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
                    child: PlatformRadioListTile<Object?>(
                      value: value,
                      enabled: choice.canPick,
                      selected: value == choice.value,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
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
