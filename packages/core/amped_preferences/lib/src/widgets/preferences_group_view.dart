import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/preference_group.dart";
import "../contracts/preference_item.dart";
import "item_dividers.dart";
import "preference_token_field.dart";
import "select_row.dart";
import "theme_modes_row.dart";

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
              if (dividerBefore(items, i)) const PlatformDivider(height: 1),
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
    final PreferenceSelect<Object?> item => PreferenceSelectRow(item),
    final PreferenceSlider item => PreferenceStopSlider(item),
    final PreferenceText item => PreferenceTextField(item, key: Key(item.id)),
    final PreferenceSwatches item => PreferenceSwatchRow(item),
    final PreferenceThemeModes item => PreferenceThemeModesRow(item),
    final PreferenceCustom item => Builder(builder: item.builder),
    final PreferenceAction item => PlatformListTile(
      enabled: item.onPressed != null,
      leading: item.icon == null ? null : PlatformGlyph(item.icon),
      title: Text(item.label),
      subtitle: item.subtitle == null ? null : Text(item.subtitle!),
      trailing: const PlatformGlyph(Icons.chevron_right),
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
    final row = PlatformCheckboxListTile(
      dense: true,
      value: toggle.value,
      onChanged: toggle.onChanged == null
          ? null
          : (value) => toggle.onChanged!(value ?? false),
      secondary: toggle.icon == null ? null : PlatformGlyph(toggle.icon),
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
  Widget build(BuildContext context) {
    if (!item.pill) {
      return PlatformListTile(
        dense: true,
        leading: item.icon == null ? null : PlatformGlyph(item.icon),
        title: Text(item.label),
        subtitle: item.subtitle == null ? null : Text(item.subtitle!),
        trailing: PreferenceSegments(item),
      );
    }
    // A pill is wide, so it takes what it needs and the words wrap in the
    // rest, instead of fitting a tile's trailing slot.
    final theme = Theme.of(context);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.label, style: theme.textTheme.titleSmall),
        if (item.subtitle != null)
          Text(
            item.subtitle!,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      // Beside its words when there is room, under them when there is not.
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth >= 480
            ? Row(
                children: [
                  Expanded(child: words),
                  const SizedBox(width: 16),
                  PreferenceSegments(item),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  words,
                  const SizedBox(height: 8),
                  PreferenceSegments(item),
                ],
              ),
      ),
    );
  }
}

/// The segmented control of a [PreferenceSegmented].
class PreferenceSegments extends StatelessWidget {
  const PreferenceSegments(this.item, {this.icons = true, super.key});

  final PreferenceSegmented<Object?> item;

  /// Whether the segments carry their pictures; a phone has no room for them.
  final bool icons;

  @override
  Widget build(BuildContext context) => switch (PlatformLookScope.of(context)) {
    PlatformLook.drawnGlass || PlatformLook.fluent => _NativeSegments(item),
    _ => _MaterialSegments(item, icons: icons),
  };
}

/// The platform's own segmented control; it shows names only.
class _NativeSegments extends StatelessWidget {
  const _NativeSegments(this.item);

  final PreferenceSegmented<Object?> item;

  @override
  Widget build(BuildContext context) {
    final values = item.values.toList();
    return IgnorePointer(
      ignoring: !item.canPick,
      child: Opacity(
        opacity: item.canPick ? 1 : 0.45,
        child: PlatformSegmented(
          labels: [for (final value in values) item.nameOf(value)],
          selected: values.indexOf(item.value),
          onSelected: (index) => item.pick(values[index]),
        ),
      ),
    );
  }
}

class _MaterialSegments extends StatelessWidget {
  const _MaterialSegments(this.item, {required this.icons});

  final PreferenceSegmented<Object?> item;
  final bool icons;

  @override
  Widget build(BuildContext context) => item.pill
      ? _Pill(item)
      : SegmentedButton<Object?>(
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
                    : PlatformGlyph(item.iconFor(value)),
                label: Text(item.nameOf(value)),
              ),
          ],
          selected: {item.value},
          onSelectionChanged: item.canPick
              ? (picked) => item.pick(picked.first)
              : null,
        );
}

/// A [PreferenceSegmented] drawn as one rounded pill with the picked segment
/// raised.
class _Pill extends StatelessWidget {
  const _Pill(this.item);

  final PreferenceSegmented<Object?> item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final value in item.values)
              Semantics(
                button: true,
                selected: value == item.value,
                child: Material(
                  color: value == item.value
                      ? scheme.surface
                      : Colors.transparent,
                  shape: StadiumBorder(
                    side: value == item.value
                        ? BorderSide(color: scheme.outline)
                        : BorderSide.none,
                  ),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: item.canPick ? () => item.pick(value) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 7,
                      ),
                      child: Text(
                        item.nameOf(value),
                        style: TextStyle(
                          fontWeight: value == item.value
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: value == item.value
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A [PreferenceSlider]: the label and the picked stop's name over a slider
/// that snaps to the stops, each labeled under its place. A label that does
/// not fit wraps within its stop's share of the width, so none overflows.
class PreferenceStopSlider extends StatelessWidget {
  const PreferenceStopSlider(this.item, {super.key});

  final PreferenceSlider item;

  /// How far the slider's track starts in from its edge (half of the 24
  /// logical pixels its thumb and overlay take).
  static const _trackInset = 12.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stops = item.stops;
    final picked = item.index.clamp(0, stops.length - 1);
    final hint = stops[picked].hint;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(item.label, style: theme.textTheme.titleSmall),
              ),
              if (item.valueLabel != null) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    item.valueLabel!,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ],
          ),
          if (item.subtitle != null)
            Text(
              item.subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.hintColor,
              ),
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              // Each label is centered in its share of the width, and the
              // track is set in so the stops fall under their labels.
              final inset =
                  (constraints.maxWidth / (2 * stops.length) - _trackInset)
                      .clamp(0.0, double.infinity);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: _trackInset,
                        ),
                        showValueIndicator: ShowValueIndicator.never,
                      ),
                      child: PlatformSlider(
                        value: picked.toDouble(),
                        max: (stops.length - 1).toDouble(),
                        divisions: stops.length - 1,
                        label: stops[picked].label,
                        onChanged: item.onChanged == null
                            ? null
                            : (value) => item.onChanged!(value.round()),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (index, stop) in stops.indexed)
                        Expanded(
                          child: InkWell(
                            onTap: item.onChanged == null
                                ? null
                                : () => item.onChanged!(index),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 2,
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    stop.label,
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: index == picked
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: index == picked
                                          ? theme.colorScheme.onSurface
                                          : theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  if (stop.detail != null)
                                    Text(
                                      stop.detail!,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: theme.hintColor),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                hint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.hintColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A [PreferenceText]: the label over its field, the explanation and the
/// tokens under it.
class PreferenceTextField extends StatelessWidget {
  const PreferenceTextField(this.item, {super.key});

  final PreferenceText item;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(item.label, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        PreferenceTokenField(
          value: item.value,
          onChanged: item.onChanged,
          legend: item.legend,
          note: item.subtitle,
          fallback: item.placeholder,
          ending: item.ending,
          presets: item.presets,
          decoration: InputDecoration(
            isDense: true,
            border: const OutlineInputBorder(),
            hintText: item.placeholder,
          ),
        ),
      ],
    ),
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
    final hints = [for (final value in choice.values) ?choice.hintOf(value)];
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
                    child: PlatformRadioListTile<Object?>(
                      value: value,
                      enabled: choice.canPick,
                      selected: value == choice.value,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      secondary: icons
                          ? PlatformGlyph(choice.iconFor(value))
                          : null,
                      title: Text(choice.nameOf(value)),
                      subtitle: hints.isEmpty
                          ? null
                          : _EvenHint(
                              hint: choice.hintOf(value) ?? "",
                              all: hints,
                            ),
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

/// A radio row's explanation, as tall as the longest of [all], so every row
/// of the choice is one size at any width.
class _EvenHint extends StatelessWidget {
  const _EvenHint({required this.hint, required this.all});

  final String hint;
  final List<String> all;

  @override
  Widget build(BuildContext context) {
    // An IndexedStack takes the size of its largest child and shows one.
    final texts = [...all, if (!all.contains(hint)) hint];
    return IndexedStack(
      index: texts.indexOf(hint),
      children: [for (final text in texts) Text(text)],
    );
  }
}

/// A [PreferenceSwatches]: the label and the picked color's name over a row of
/// round swatches, the picked one ringed and ticked.
class PreferenceSwatchRow extends StatelessWidget {
  const PreferenceSwatchRow(this.item, {super.key});

  final PreferenceSwatches item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final picked = item.swatches
        .where((swatch) => swatch.id == item.value)
        .firstOrNull;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(item.label, style: theme.textTheme.titleSmall),
              ),
              if (picked != null) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    picked.label,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ],
          ),
          if (item.subtitle != null)
            Text(item.subtitle!, style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final swatch in item.swatches)
                _Swatch(
                  swatch,
                  picked: swatch.id == item.value,
                  onTap: item.onChanged == null
                      ? null
                      : switch (swatch.onPick) {
                          final pick? => () => pick(context),
                          null => () => item.onChanged!(swatch.id),
                        },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.swatch, {required this.picked, required this.onTap});

  final PreferenceSwatch swatch;
  final bool picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = swatch.color;
    final mark = color == null
        ? scheme.onSurface
        : ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Tooltip(
      message: swatch.label,
      child: Semantics(
        button: true,
        selected: picked,
        label: swatch.label,
        excludeSemantics: true,
        onTap: onTap,
        child: InkResponse(
          key: ValueKey(("swatch", swatch.id)),
          onTap: onTap,
          radius: 22,
          // A full touch target around a smaller disc.
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: picked ? scheme.onSurface : scheme.outlineVariant,
                    width: picked ? 2 : 1,
                  ),
                ),
                padding: const EdgeInsets.all(3),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                  child: picked || color == null
                      ? PlatformGlyph(
                          picked ? Icons.check : Icons.add,
                          size: 15,
                          color: mark,
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
