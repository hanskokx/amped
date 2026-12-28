import "package:flutter/foundation.dart" show VoidCallback, immutable;
import "package:material_ui/material_ui.dart"
    show BuildContext, Color, IconData, ThemeMode, ValueChanged, WidgetBuilder;

/// One setting a preference shows: a switch, a choice among values (radios or segments), or an
/// action to take. An item carries what it shows — an id, a label, an
/// optional subtitle and icon — resolved for the language it is built in,
/// and how to change it. A feature builds its items from the settings it
/// owns; the renderers show them.
sealed class PreferenceItem {
  const PreferenceItem({
    required this.id,
    required this.label,
    this.subtitle,
    this.icon,
  });

  /// What the setting is called by, stable between runs: the handle the app
  /// and the tests use, not something shown.
  final String id;

  /// The setting's name, as shown. A choice whose group heading already names
  /// it may leave this empty, and its radios are shown without a label.
  final String label;

  /// A line of explanation under the label, if it has one.
  final String? subtitle;

  /// The picture beside the setting, if it has one.
  final IconData? icon;
}

/// A setting that is on or off, shown as a checkbox row on the desktop and a
/// switch on a phone. [onChanged] null makes it read-only here, which is also
/// how a setting that depends on another shows it is not available.
final class PreferenceToggle extends PreferenceItem {
  const PreferenceToggle({
    required super.id,
    required super.label,
    required this.value,
    required this.onChanged,
    this.indented = false,
    super.subtitle,
    super.icon,
  });

  /// Whether the setting is on.
  final bool value;

  /// Whether this setting hangs off the one before it — a refinement of it —
  /// and is shown set in beneath it.
  final bool indented;

  /// Turns the setting on or off; null when it cannot be changed here.
  final ValueChanged<bool>? onChanged;
}

/// A setting picked from [values], shown as one radio among them. [labelOf]
/// names each value; [subtitleOf] gives a value a line of explanation, and
/// [iconOf] a picture. A null [onChanged] makes it read-only here.
///
/// Pictures are shown only when every value has its own: a row of radios that
/// all wore the same icon, or only some of them one, would say nothing.
///
/// The renderers hold items as [PreferenceItem], so they reach the values
/// through [value] and [values] (which read safely at any [T]) and the label
/// and the change through [nameOf] and [pick] — [labelOf] and the setter are
/// contravariant in [T], so reading them as [Object?] would throw.
final class PreferenceChoice<T> extends PreferenceItem {
  const PreferenceChoice({
    required super.id,
    required super.label,
    required this.value,
    required this.values,
    required this._labelOf,
    required this._onChanged,
    this._subtitleOf,
    this._iconOf,
    super.subtitle,
    super.icon,
  });

  /// The value picked now.
  final T value;

  /// The values that can be picked, in the order they are shown.
  final List<T> values;

  final String Function(T value) _labelOf;
  final String? Function(T value)? _subtitleOf;
  final IconData? Function(T value)? _iconOf;
  final ValueChanged<T>? _onChanged;

  /// Whether a value can be picked here; false when read-only.
  bool get canPick => _onChanged != null;

  /// The name of [value], as shown beside its radio.
  ///
  /// Takes the value as [Object?] because renderers hold the item erased; it
  /// is one of [values], so the cast back to [T] holds.
  String nameOf(Object? value) => _labelOf(value as T);

  /// The line of explanation under [value]'s name, if it has one.
  String? hintOf(Object? value) => _subtitleOf?.call(value as T);

  /// The picture beside [value], if it has one.
  IconData? iconFor(Object? value) => _iconOf?.call(value as T);

  /// Whether the values are shown with pictures: only when each has its own.
  bool get hasOptionIcons =>
      _iconOf != null && values.every((value) => iconFor(value) != null);

  /// Picks [value], which must be one of [values]; does nothing when
  /// read-only here.
  void pick(Object? value) => _onChanged?.call(value as T);
}

/// A [value] picked from a drop-down list on one row, for a choice too long to
/// lay out as radios. With [ascending], the row ends in an arrow that turns the
/// order around: what something is sorted by, and which way.
final class PreferenceSelect<T> extends PreferenceItem {
  const PreferenceSelect({
    required super.id,
    required super.label,
    required this.value,
    required this.values,
    required this._labelOf,
    required this._onChanged,
    this.ascending,
    this.ascendingLabel,
    this.descendingLabel,
    this.onAscending,
    super.subtitle,
    super.icon,
  });

  final T value;
  final List<T> values;
  final String Function(T value) _labelOf;
  final ValueChanged<T>? _onChanged;

  /// Which way the order runs; null has no arrow.
  final bool? ascending;

  /// What the arrow says of each way.
  final String? ascendingLabel;
  final String? descendingLabel;
  final ValueChanged<bool>? onAscending;

  bool get canPick => _onChanged != null;

  String nameOf(Object? value) => _labelOf(value as T);

  /// Picks [value], which must be one of [values].
  void pick(Object? value) => _onChanged?.call(value as T);
}

/// A setting picked from a few short [values] (two or three), shown as a
/// segmented control at the end of a row that carries the [label]: a sort
/// order's "Ascending" and "Descending", say. Like [PreferenceChoice] it is
/// held erased, so the renderers read it through [nameOf], [iconFor] and
/// [pick]. A null onChanged makes it read-only here.
final class PreferenceSegmented<T> extends PreferenceItem {
  const PreferenceSegmented({
    required super.id,
    required super.label,
    required this.value,
    required this.values,
    required this._labelOf,
    required this._onChanged,
    this._iconOf,
    this.pill = false,
    super.subtitle,
    super.icon,
  });

  /// The value picked now.
  final T value;

  /// The values that can be picked, in the order they are shown.
  final List<T> values;

  /// Whether the segments are drawn as one rounded pill, the picked one
  /// raised, instead of as a row of buttons: for a choice of two that reads
  /// as a switch between modes.
  final bool pill;

  final String Function(T value) _labelOf;
  final IconData? Function(T value)? _iconOf;
  final ValueChanged<T>? _onChanged;

  /// Whether a value can be picked here; false when read-only.
  bool get canPick => _onChanged != null;

  /// The name of [value], as shown in its segment.
  String nameOf(Object? value) => _labelOf(value as T);

  /// The picture in [value]'s segment, if it has one.
  IconData? iconFor(Object? value) => _iconOf?.call(value as T);

  /// Picks [value], which must be one of [values]; does nothing when
  /// read-only here.
  void pick(Object? value) => _onChanged?.call(value as T);
}

/// A setting typed as a line of text, shown as a field under its label. The
/// [placeholder] shows in the field while nothing is typed. A null
/// [onChanged] makes it read-only here.
final class PreferenceText extends PreferenceItem {
  const PreferenceText({
    required super.id,
    required super.label,
    required this.value,
    required this.onChanged,
    this.placeholder,
    this.legend = const [],
    this.ending,
    this.presets = const [],
    super.subtitle,
    super.icon,
  });

  /// What is typed now.
  final String value;

  /// What an empty [value] stands for, shown dimmed until the field is used.
  final String? placeholder;

  /// What the text should go on ending in: a token added with no cursor in the
  /// field goes ahead of it.
  final String? ending;

  /// Ready-made texts offered under the field, as (name, text).
  final List<(String, String)> presets;

  /// What the words that may be typed stand for, as (word, meaning), listed
  /// under the field.
  final List<(String, String)> legend;

  /// Takes what is typed, as it is typed; null when it cannot be changed here.
  final ValueChanged<String>? onChanged;
}

/// A setting that is not a value but something to do — opening a page or a
/// window — shown as a button or a link. [onPressed] null makes it take no
/// action here.
final class PreferenceAction extends PreferenceItem {
  const PreferenceAction({
    required super.id,
    required super.label,
    required this.onPressed,
    super.subtitle,
    super.icon,
  });

  /// Takes the action; null when it cannot be taken here.
  final VoidCallback? onPressed;
}

/// One stop of a [PreferenceSlider]: a [label] under the stop and, under
/// that, an optional [detail].
@immutable
final class PreferenceStop {
  const PreferenceStop({required this.label, this.detail, this.hint});

  /// The stop's name, shown under it.
  final String label;

  /// A smaller line under the name.
  final String? detail;

  /// A line of explanation shown under the slider while this stop is picked.
  final String? hint;
}

/// A setting picked from a few ordered [stops], shown as a slider that snaps
/// to them, each stop labeled. [index] is the stop picked now; a null
/// [onChanged] makes it read-only here. [valueLabel] is the name of the picked
/// stop, shown at the end of the label's row.
final class PreferenceSlider extends PreferenceItem {
  const PreferenceSlider({
    required super.id,
    required super.label,
    required this.stops,
    required this.index,
    required this.onChanged,
    this.valueLabel,
    super.subtitle,
    super.icon,
  }) : assert(index >= 0, "index is a stop");

  /// The stops, from the lowest to the highest.
  final List<PreferenceStop> stops;

  /// The stop picked now.
  final int index;

  /// What the picked stop is called, at the end of the label's row.
  final String? valueLabel;

  /// Picks the stop at an index; null when it cannot be changed here.
  final ValueChanged<int>? onChanged;
}

/// A group's content that the model has no item for.
final class PreferenceCustom extends PreferenceItem {
  const PreferenceCustom({
    required super.id,
    required super.label,
    required this.builder,
  });

  final WidgetBuilder builder;
}

/// One color a [PreferenceSwatches] offers. A null [color] is one that is not
/// the setting's own, and is shown as a picture of where it comes from.
@immutable
final class PreferenceSwatch {
  const PreferenceSwatch({
    required this.id,
    required this.label,
    this.color,
    this.onPick,
  });

  final String id;

  /// The color's name, shown as its tooltip and read out.
  final String label;

  /// The swatch's color; null shows a plus, for a color still to be chosen.
  final Color? color;

  /// What picking it does, in place of the row's `onChanged`: such as asking
  /// for the color first.
  final void Function(BuildContext context)? onPick;
}

/// A color picked from [swatches], shown as a row of them. [value] is the id of
/// the one picked now.
final class PreferenceSwatches extends PreferenceItem {
  const PreferenceSwatches({
    required super.id,
    required super.label,
    required this.value,
    required this.swatches,
    required this.onChanged,
    super.subtitle,
    super.icon,
  });

  final String value;
  final List<PreferenceSwatch> swatches;

  /// Picks a swatch by its id; null when it cannot be changed here.
  final ValueChanged<String>? onChanged;
}

/// What a [PreferenceThemeModes] draws in each mode's colors.
enum ThemeModeDrawing {
  /// The player: a spectrum over a transport.
  player,

  /// The studios' editor: a `< />`.
  code,
}

/// The light, dark or system theme, shown as a small drawing of each. A null
/// [onChanged] makes it read-only here.
final class PreferenceThemeModes extends PreferenceItem {
  const PreferenceThemeModes({
    required super.id,
    required super.label,
    required this.value,
    required this.labelOf,
    required this.onChanged,
    this.drawing = ThemeModeDrawing.player,
    super.subtitle,
    super.icon,
  });

  final ThemeModeDrawing drawing;
  final ThemeMode value;
  final String Function(ThemeMode mode) labelOf;
  final ValueChanged<ThemeMode>? onChanged;
}
