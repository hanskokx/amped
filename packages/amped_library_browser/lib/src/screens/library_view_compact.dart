import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart"
    show
        IconButton,
        Icons,
        Material,
        MaterialLocalizations,
        Switch,
        TimeOfDay,
        showModalBottomSheet;
import "package:window_dock/window_dock.dart";

import "../widgets/cover_grid.dart";
import "../widgets/description_text.dart";
import "../widgets/offline_badge.dart";

import "library_view.dart";
import "library_view_chrome.dart";
import "library_view_controls.dart";
import "library_view_podcast.dart";
import "library_view_toolbar.dart";
import "library_view_touch.dart";
import "library_view_tracks.dart";

/// What a phone's library has over the tablet's: bigger targets, and the
/// layout, sort and filters behind one View button, in a sheet with words
/// instead of a line of glyphs. It is chosen by the library's width alone
/// ([LibraryView.sourcesOnTop]), so a window that grows or shrinks across the
/// breakpoint changes layout with its state (source, search, sort, layout,
/// selection) kept, the same view building both.
const double compactTarget = 48;
const double compactShortTarget = 40;

/// The height of the search bar above a library (the playlist's), and of the
/// buttons beside it, which are as tall, and as wide (a square) for those
/// with only an icon, with their icons in proportion.
const double barHeight = 31;
const double barButtonHeight = barHeight;
const double barButtonWidth = barHeight;
const double barIconSize = 20;

/// How much the corners of the bar's controls are rounded.
const BorderRadius barRadius = BorderRadius.all(Radius.circular(3));

/// What the View sheet holds, of the source shown.
class ViewSpec {
  const ViewSpec({
    required this.localizations,
    required this.colors,
    this.layouts,
    this.sortChoices = const [],
    this.filters,
    this.toggles = const [],
    this.sortAscending,
    this.onFlipSort,
  });

  final AppLocalizations localizations;
  final PlEditConfig colors;

  /// The layouts to pick from.
  final LayoutButtons? layouts;

  /// The columns to sort by, with the direction on the one sorted by.
  final List<NativeMenuItem> sortChoices;

  /// Filters such as hiding what was listened to.
  final Widget? filters;

  /// Filters that are switched on and off, as rows with a switch.
  final List<ViewToggle> toggles;

  /// Which way the sort goes, and what reverses it: the icon across from the
  /// Sort by heading. Null where the source has no direction to flip.
  final bool? sortAscending;
  final VoidCallback? onFlipSort;

  /// Opens the sheet from [context], which is in the touch library.
  Future<void> show(BuildContext context) {
    final touch = Touch.maybeOf(context);
    final l = localizations;
    final font = colors.fontName.isEmpty ? "Arial" : colors.fontName;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.normalBg,
      shape: Border(top: BorderSide(color: colors.normal, width: 2)),
      builder: (sheet) {
        void close() => Navigator.of(sheet).pop();
        Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              color: colors.normal.withAlpha(170),
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        );
        final content = Material(
          color: colors.normalBg,
          textStyle: TextStyle(color: colors.normal, fontFamily: font),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                    child: Text(
                      l.mlTouchView,
                      style: TextStyle(
                        color: colors.current,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (layouts case final layouts?) ...[
                    heading(l.mlTouchViewLayout),
                    layouts.forSheet(close),
                  ],
                  if (sortChoices.isNotEmpty) ...[
                    SortHeading(
                      colors: colors,
                      text: l.mlTouchViewSort,
                      ascending: sortAscending,
                      onFlip: onFlipSort,
                      ascendingLabel: l.mlTouchSortAscending,
                      descendingLabel: l.mlTouchSortDescending,
                    ),
                    for (final choice in sortChoices)
                      SheetRow(
                        key: ValueKey("view-sort:${choice.label}"),
                        colors: colors,
                        label: choice.label,
                        on: choice.checked,
                        onTap: () {
                          close();
                          choice.onSelected?.call();
                        },
                      ),
                  ],
                  if (filters != null || toggles.isNotEmpty)
                    heading(l.mlTouchViewFilters),
                  for (final toggle in toggles)
                    SheetSwitch(
                      key: ValueKey("view-toggle:${toggle.label}"),
                      colors: colors,
                      toggle: toggle,
                    ),
                  if (filters case final filters?)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      // A filter was chosen: the sheet has done its part.
                      child: Listener(
                        onPointerUp: (_) => scheduleMicrotask(close),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: filters,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
        if (touch == null) return content;
        return Touch(
          short: touch.short,
          selecting: touch.selecting,
          onSelecting: touch.onSelecting,
          onSelectAll: touch.onSelectAll,
          compact: touch.compact,
          selectedCount: touch.selectedCount,
          allSelected: touch.allSelected,
          child: content,
        );
      },
    );
  }
}

/// A filter of the View sheet that is on or off.
class ViewToggle {
  const ViewToggle({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
}

/// The Sort by heading, with the icon across from it that reverses the sort.
class SortHeading extends StatefulWidget {
  const SortHeading({
    super.key,
    required this.colors,
    required this.text,
    required this.ascendingLabel,
    required this.descendingLabel,
    this.ascending,
    this.onFlip,
  });

  final PlEditConfig colors;
  final String text;
  final bool? ascending;
  final VoidCallback? onFlip;

  /// What the icon is called while the sort is ascending (it reverses it) and
  /// while it is descending.
  final String ascendingLabel;
  final String descendingLabel;

  @override
  State<SortHeading> createState() => SortHeadingState();
}

class SortHeadingState extends State<SortHeading> {
  late bool? _ascending = widget.ascending;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final ascending = _ascending;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              widget.text.toUpperCase(),
              style: TextStyle(
                color: colors.normal.withAlpha(170),
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          ),
          if (ascending != null && widget.onFlip != null)
            Semantics(
              button: true,
              label: ascending ? widget.descendingLabel : widget.ascendingLabel,
              child: GestureDetector(
                key: const ValueKey("view-sort-direction"),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  widget.onFlip!();
                  setState(() => _ascending = !ascending);
                },
                child: SizedBox.square(
                  dimension: compactTarget,
                  child: ExcludeSemantics(
                    child: Icon(
                      ascending ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 22,
                      color: colors.current,
                    ),
                  ),
                ),
              ),
            )
          else
            const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// A row of the View sheet with a switch across from what it says.
class SheetSwitch extends StatefulWidget {
  const SheetSwitch({required this.colors, required this.toggle, super.key});

  final PlEditConfig colors;
  final ViewToggle toggle;

  @override
  State<SheetSwitch> createState() => SheetSwitchState();
}

class SheetSwitchState extends State<SheetSwitch> {
  late bool _value = widget.toggle.value;

  void _set(bool value) {
    setState(() => _value = value);
    widget.toggle.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _set(!_value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: compactTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.toggle.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.normal, fontSize: 16),
                  ),
                ),
                Switch(
                  value: _value,
                  onChanged: _set,
                  activeThumbColor: colors.current,
                  activeTrackColor: colors.selectedBg,
                  inactiveThumbColor: colors.normal,
                  inactiveTrackColor: colors.normalBg,
                  trackOutlineColor: WidgetStatePropertyAll(
                    colors.normal.withAlpha(140),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row of the View sheet: an icon, what it says, and a tick when it is the
/// choice made.
class SheetRow extends StatelessWidget {
  const SheetRow({
    required this.colors,
    required this.label,
    required this.onTap,
    this.on = false,
    this.icon,
    super.key,
  });

  final PlEditConfig colors;
  final String label;
  final VoidCallback onTap;
  final bool on;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = on ? colors.current : colors.normal;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ColoredBox(
          color: on ? colors.selectedBg : colors.normalBg,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: compactTarget),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  if (icon != null) ...[
                    ExcludeSemantics(child: Icon(icon, size: 20, color: color)),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontSize: 16,
                        fontWeight: on ? FontWeight.bold : null,
                      ),
                    ),
                  ),
                  if (on)
                    ExcludeSemantics(
                      child: Icon(Icons.check, size: 20, color: color),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The layouts as rows with their names, for the View sheet.
Widget layoutSheetRows(LayoutButtons buttons) => SheetLayouts(buttons);

class SheetLayouts extends StatefulWidget {
  const SheetLayouts(this.buttons, {super.key});

  final LayoutButtons buttons;

  @override
  State<SheetLayouts> createState() => SheetLayoutsState();
}

class SheetLayoutsState extends State<SheetLayouts> {
  /// The cover width while the slider is dragged: the sheet isn't rebuilt by
  /// the library meanwhile.
  double? _size;

  @override
  Widget build(BuildContext context) {
    final b = widget.buttons;
    final colors = b.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final own in [
          MusicLayout.tracks,
          MusicLayout.drill,
          MusicLayout.browser,
          MusicLayout.split,
          MusicLayout.covers,
        ])
          if (b.layouts.contains(own)) ...[
            SheetRow(
              key: ValueKey("view-layout:${own.name}"),
              colors: colors,
              label: b.labelOf(own),
              icon: layoutIcons[own],
              on: b.layout == own,
              onTap: () {
                b.onLayout(own);
                b.onPicked?.call();
              },
            ),
            if (own == MusicLayout.covers &&
                b.layout == own &&
                b.onCoverSize != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                child: Row(
                  children: [
                    Text(b.localizations.mlCoverSize),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: compactTarget,
                        child: SizeSlider(
                          colors: colors,
                          value:
                              _size ??
                              b.coverSize ??
                              CoverGrid.defaultTileWidth,
                          min: CoverGrid.minTileWidth,
                          max: CoverGrid.maxTileWidth,
                          onChanged: (size) {
                            setState(() => _size = size);
                            b.onCoverSize!(size);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
      ],
    );
  }
}

/// The icon of each layout, in the buttons and in the View sheet.
const layoutIcons = {
  MusicLayout.tracks: Icons.view_list,
  MusicLayout.drill: Icons.view_column,
  MusicLayout.browser: Icons.view_sidebar,
  MusicLayout.split: Icons.view_agenda,
  MusicLayout.covers: Icons.grid_view,
};

/// The arrow of a column sorted ascending or descending.
Widget sortArrow(bool ascending, Color color, {double size = 11}) => Icon(
  ascending ? Icons.arrow_upward : Icons.arrow_downward,
  key: ValueKey(ascending ? "sort-arrow:up" : "sort-arrow:down"),
  size: size,
  color: color,
);

/// The View button, beside the search field.
class ViewButton extends StatelessWidget {
  const ViewButton({super.key, required this.colors, required this.spec});

  final PlEditConfig colors;
  final ViewSpec spec;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      key: const ValueKey("library-view"),
      behavior: HitTestBehavior.opaque,
      onTap: () => unawaited(spec.show(context)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: barRadius,
          color: colors.normalBg,
          border: Border.all(color: colors.normal.withAlpha(140)),
        ),
        child: SizedBox(
          height: compactTarget,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Icon(Icons.tune, size: 18, color: colors.normal),
                ),
                const SizedBox(width: 6),
                Text(
                  spec.localizations.mlTouchView,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: colors.normal,
                    fontWeight: FontWeight.bold,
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

/// How tall a phone's two-line row is, and in a short window.
const double compactRowHeight = 60;
const double compactShortRowHeight = 52;

/// A date as the device writes it, such as `Jan 12, 2024`, and with
/// [withTime] the hours and minutes too (in the device's 12 or 24 hour clock),
/// if the date has a time of day. Without the device's formats: `2024-01-12`.
String deviceDate(
  BuildContext context,
  DateTime? date, {
  bool withTime = false,
}) {
  if (date == null) return "";
  final material = Localizations.of<MaterialLocalizations>(
    context,
    MaterialLocalizations,
  );
  if (material == null) return TrackItem.date(date);
  final local = date.toLocal();
  final day = material.formatShortDate(local);
  // A date alone (midnight, as feeds without a time give) has no time to show.
  if (!withTime || (date.hour == 0 && date.minute == 0)) return day;
  final time = material.formatTimeOfDay(
    TimeOfDay.fromDateTime(local),
    alwaysUse24HourFormat:
        MediaQuery.maybeOf(context)?.alwaysUse24HourFormat ?? false,
  );
  return "$day, $time";
}

/// What a row says under its title on a phone: the artist, the album, the
/// and the date of a track or episode, as the columns shown order them,
/// without those a row has no room for (the number). The length is apart, for
/// the right edge, and the progress too is left out when [filled]: the row
/// shows it by its background. The rating too is apart, above the length.
({String text, String length, String rating}) _compactSubtitle(
  BuildContext context,
  TrackTags track,
  List<LibraryColumn>? columns, {
  bool filled = false,
}) {
  final parts = <String>[];
  var length = "";
  var rating = "";
  void add(String? text) {
    if (text != null && text.trim().isNotEmpty) parts.add(text);
  }

  for (final column
      in columns ?? const [LibraryColumn.artist, LibraryColumn.length]) {
    switch (column) {
      case LibraryColumn.title:
      case LibraryColumn.number:
      case LibraryColumn.season:
      case LibraryColumn.episode:
        break;
      case LibraryColumn.artist:
      case LibraryColumn.showName:
        add(NameDisplayScope.of(context, track.artist));
      case LibraryColumn.album:
        add(NameDisplayScope.of(context, track.album));
      case LibraryColumn.genre:
        add(track.genres.join(", "));
      case LibraryColumn.year:
        add(track.year?.toString());
      case LibraryColumn.published:
      case LibraryColumn.aired:
        add(deviceDate(context, track.published, withTime: true));
      case LibraryColumn.added:
        add(deviceDate(context, track.added));
      case LibraryColumn.lastWatched:
        add(deviceDate(context, track.lastWatched));
      case LibraryColumn.length:
        length = TrackItem.time(track.duration);
      case LibraryColumn.progress:
        final fraction = track.progress;
        if (!filled && fraction != null && fraction > 0) {
          add("${(fraction * 100).round()}%");
        }
      case LibraryColumn.rating:
        final stars =
            RatingScope.of(context)?.ratingOf(track.path) ?? track.rating ?? 0;
        if (stars > 0) rating = "★" * stars;
    }
  }
  return (text: parts.join(" · "), length: length, rating: rating);
}

/// A track or episode on a phone: its title, and under it what the columns
/// would have shown. While selecting, a box on the left says which are.
/// Hands the compact rows below it a picture to show before each row, made
/// from the row's track.
class RowCovers extends InheritedWidget {
  const RowCovers({super.key, required this.cover, required super.child});

  final Widget Function(TrackTags track) cover;

  static Widget Function(TrackTags track)? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RowCovers>()?.cover;

  @override
  bool updateShouldNotify(RowCovers old) => false;
}

/// How big the picture before a row is, and how rounded.
const double rowCoverSize = 44;
const double rowCoverRadius = 8;

/// The picture before a row: loaded when [load] gives it, with [icon] in its
/// place until then, and where there is none.
class RowCover extends StatefulWidget {
  const RowCover({
    required this.colors,
    required this.icon,
    required this.load,
    this.size = rowCoverSize,
    super.key,
  });

  final PlEditConfig colors;
  final IconData icon;
  final Future<ImageProvider?> Function()? load;

  /// How wide and tall it is.
  final double size;

  @override
  State<RowCover> createState() => RowCoverState();
}

class RowCoverState extends State<RowCover> {
  ImageProvider? coverImage;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final image = await widget.load?.call();
    if (mounted && image != null) setState(() => coverImage = image);
  }

  @override
  Widget build(BuildContext context) {
    final image = coverImage;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(rowCoverRadius),
        child: SizedBox.square(
          dimension: widget.size,
          child: image == null
              ? ColoredBox(
                  color: widget.colors.normal.withAlpha(30),
                  child: Icon(
                    widget.icon,
                    size: widget.size / 2,
                    color: widget.colors.normal.withAlpha(140),
                  ),
                )
              : Image(
                  image: image,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => ColoredBox(
                    color: widget.colors.normal.withAlpha(30),
                  ),
                ),
        ),
      ),
    );
  }
}

class CompactTrackRow extends StatelessWidget {
  const CompactTrackRow({
    super.key,
    required this.track,
    required this.colors,
    required this.columns,
    required this.selected,
    required this.selecting,
    required this.color,
    required this.onSelect,
    required this.onPlay,
    required this.onContextMenu,
    this.progress,
  });

  /// How much was played (0 to 1), to fill the row as far; null for no fill.
  final double? progress;

  final TrackTags track;
  final PlEditConfig colors;
  final List<LibraryColumn>? columns;
  final bool selected;
  final bool selecting;

  /// The text color of the row.
  final Color color;
  final VoidCallback onSelect;
  final VoidCallback onPlay;
  final VoidCallback onContextMenu;

  @override
  Widget build(BuildContext context) {
    final subtitle = _compactSubtitle(
      context,
      track,
      columns,
      filled: progress != null,
    );
    final dim = color.withAlpha(selected ? 210 : 170);
    return Tap(
      behavior: HitTestBehavior.opaque,
      onTap: onSelect,
      onDoubleTap: onPlay,
      onSecondaryTap: onContextMenu,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? colors.selectedBg : colors.normalBg,
          border: Border(
            bottom: BorderSide(color: colors.normal.withAlpha(40)),
          ),
        ),
        child: Stack(
          children: [
            if (progress case final played? when played > 0)
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    key: ValueKey("progress-fill:${track.path}"),
                    widthFactor: played.clamp(0.0, 1.0),
                    heightFactor: 1,
                    child: ColoredBox(color: colors.current.withAlpha(32)),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  if (selecting) ...[
                    ExcludeSemantics(
                      child: DecoratedBox(
                        key: ValueKey("check:${track.path}"),
                        decoration: BoxDecoration(
                          color: selected ? colors.current : null,
                          border: Border.all(color: color, width: 2),
                        ),
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: selected
                              ? Icon(
                                  Icons.check,
                                  size: 16,
                                  color: colors.selectedBg,
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  if (RowCovers.maybeOf(context)?.call(track)
                      case final cover?) ...[
                    cover,
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                track.title == null
                                    ? TrackItem.label(track)
                                    : NameDisplayScope.of(context, track.title),
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            // Right above the length on the line below.
                            if (OfflineCopies.has(context, track.path)) ...[
                              const SizedBox(width: 8),
                              OfflineBadge(color: color),
                            ],
                            if (subtitle.rating.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Text(
                                subtitle.rating,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 12,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (subtitle.text.isNotEmpty ||
                            subtitle.length.isNotEmpty)
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  subtitle.text,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: dim,
                                    fontSize: 12,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              if (subtitle.length.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Text(
                                  subtitle.length,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    color: dim,
                                    fontSize: 12,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The strip under the library on a phone: how many are listed or selected,
/// and 48 point buttons. While selecting, the first button is Done and there
/// is one that selects all.
Widget compactStatusRow(StatusRow row, Touch touch) =>
    CompactStatusRow(row: row, touch: touch);

class CompactStatusRow extends StatelessWidget {
  const CompactStatusRow({super.key, required this.row, required this.touch});

  final StatusRow row;
  final Touch touch;

  @override
  Widget build(BuildContext context) {
    final l = row.localizations;
    final colors = row.colors;
    // In a short window the buttons are a little smaller, and share a line
    // with the status.
    final target = touch.short ? compactShortTarget : compactTarget;
    Widget button(
      Key key,
      String label,
      VoidCallback onTap, {
      bool enabled = true,
      bool primary = false,
      String? semanticLabel,
    }) {
      final color = primary ? colors.current : colors.normal;
      return Semantics(
        button: true,
        enabled: enabled,
        label: semanticLabel,
        excludeSemantics: semanticLabel != null,
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: Opacity(
            opacity: enabled ? 1 : 0.4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: barRadius,
                color: primary ? colors.selectedBg : colors.normalBg,
                border: Border.all(
                  color: colors.normal.withAlpha(primary ? 200 : 90),
                ),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: target,
                  minHeight: target,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TouchStatusRow.statusButtonPadding,
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final buttons = [
      if (touch.selecting) ...[
        button(
          const ValueKey("library-select-all"),
          touch.allSelected ? l.mlTouchNone : l.mlTouchAll,
          touch.onSelectAll,
          semanticLabel: touch.allSelected ? l.selectNone : l.selectAll,
        ),
        button(
          const ValueKey("library-select"),
          l.mlTouchDone,
          touch.onSelecting,
        ),
      ] else
        button(
          const ValueKey("library-select"),
          l.mlTouchSelect,
          touch.onSelecting,
        ),
      button(
        const ValueKey("library-enqueue"),
        row.enqueueText,
        row.onEnqueue,
        enabled: row.enabled,
      ),
      button(
        const ValueKey("library-play"),
        row.playText,
        row.onPlay,
        enabled: row.enabled,
        primary: true,
      ),
    ];
    final status = touch.selecting
        ? DefaultTextStyle.merge(
            style: TextStyle(
              color: colors.current,
              fontWeight: FontWeight.bold,
            ),
            child: Text(
              l.mlTouchSelectedCount(touch.selectedCount),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
            ),
          )
        : row.status;
    // Smaller in a box too narrow for them all.
    final buttonRow = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, button) in buttons.indexed) ...[
            if (i > 0) const SizedBox(width: 4),
            button,
          ],
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.normal.withAlpha(90))),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: touch.short
            ? Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: status,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(flex: 3, child: buttonRow),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The status has a line of its own: the buttons take most
                  // of the width of a narrow screen.
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: status,
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: buttonRow,
                  ),
                ],
              ),
      ),
    );
  }
}

/// What a phone has in place of the Details panel under the library: a bar
/// with the title of what is selected, which opens the details in a sheet.
class DetailsBar extends StatelessWidget {
  const DetailsBar({super.key, required this.panel});

  final DetailsPanel panel;

  @override
  Widget build(BuildContext context) {
    final colors = panel.colors;
    return Semantics(
      button: true,
      label: panel.label,
      child: GestureDetector(
        key: const ValueKey("library-details"),
        behavior: HitTestBehavior.opaque,
        onTap: () => unawaited(_show(context)),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.normal.withAlpha(90))),
          ),
          child: SizedBox(
            height: compactTarget,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      Icons.info_outline,
                      size: 18,
                      color: colors.normal,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    panel.label,
                    style: TextStyle(
                      color: colors.normal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      panel.details.title,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: colors.normal.withAlpha(170)),
                    ),
                  ),
                  ExcludeSemantics(
                    child: Icon(
                      Icons.expand_less,
                      size: 22,
                      color: colors.normal,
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

  Future<void> _show(BuildContext context) {
    final touch = Touch.maybeOf(context);
    final colors = panel.colors;
    final font = colors.fontName.isEmpty ? "Arial" : colors.fontName;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.normalBg,
      shape: Border(top: BorderSide(color: colors.normal, width: 2)),
      builder: (sheet) {
        // As tall as what it shows, up to most of the screen.
        final height = MediaQuery.sizeOf(sheet).height * 0.8;
        Widget panelOf(Details details) => DetailsPanel(
          key: ValueKey(details.cover?.key),
          inSheet: true,
          details: details,
          colors: colors,
          label: panel.label,
          maxHeight: min(160, height / 3),
          totalMax: height,
          collapsed: false,
          onToggle: () => Navigator.of(sheet).pop(),
          extra: max(0, height - min(160, height / 3) - 56),
          onGrow: (_, _) {},
          onOpenArtwork: panel.onOpenArtwork,
          onSeek: panel.onSeek,
        );
        final pages = panel.pages;
        final body = pages.length < 2
            ? panelOf(panel.details)
            : _DetailsPages(
                colors: colors,
                initial: panel.page.clamp(0, pages.length - 1),
                pages: [for (final details in pages) panelOf(details)],
                height: height,
              );
        final content = Material(
          color: colors.normalBg,
          textStyle: TextStyle(color: colors.normal, fontFamily: font),
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: height),
              child: body,
            ),
          ),
        );
        if (touch == null) return content;
        return Touch(
          short: touch.short,
          selecting: touch.selecting,
          onSelecting: touch.onSelecting,
          onSelectAll: touch.onSelectAll,
          compact: touch.compact,
          selectedCount: touch.selectedCount,
          allSelected: touch.allSelected,
          child: content,
        );
      },
    );
  }
}

/// The body of the Details sheet.
extension DetailsSheetBody on DetailsPanelState {
  Widget sheetBody() {
    final colors = widget.colors;
    final details = widget.details;
    final image = coverImage;
    final cover = image != null && !coverFailed;
    TextStyle style({bool bold = false, double size = 14}) => TextStyle(
      color: colors.normal,
      fontSize: size,
      fontWeight: bold ? FontWeight.bold : null,
      height: 1.3,
    );
    int? pointer;
    Offset? dragStart;
    var dismissed = false;
    // Track drags before the sheet's scroll view claims vertical gestures.
    final heading = Listener(
      onPointerDown: (event) {
        pointer = event.pointer;
        dragStart = event.position;
        dismissed = false;
      },
      onPointerMove: (event) {
        final start = dragStart;
        if (event.pointer != pointer || dismissed || start == null) return;
        final movement = event.position - start;
        if (movement.dy > 24 && movement.dy > movement.dx.abs()) {
          dismissed = true;
          widget.onToggle();
        }
      },
      onPointerUp: (_) {
        pointer = null;
        dragStart = null;
      },
      onPointerCancel: (_) {
        pointer = null;
        dragStart = null;
      },
      child: GestureDetector(
        key: const ValueKey("library-details-heading"),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onToggle,
        child: Semantics(
          button: true,
          label: widget.label,
          child: SizedBox(
            height: compactTarget,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    details.title,
                    style: style(
                      bold: true,
                      size: 18,
                    ).copyWith(color: colors.current),
                  ),
                ),
                ExcludeSemantics(
                  child: SizedBox(
                    key: const ValueKey("library-details-close"),
                    width: compactTarget,
                    child: Center(
                      child: Icon(
                        Icons.keyboard_arrow_down,
                        size: 32,
                        color: colors.normal,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading,
          if (details.meta.isNotEmpty)
            Text(
              details.meta,
              style: style().copyWith(color: colors.normal.withAlpha(190)),
            ),
          if (cover) ...[
            const SizedBox(height: 12),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 240,
                  maxHeight: 240,
                ),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onOpenArtwork == null
                      ? null
                      : () => widget.onOpenArtwork!(image),
                  child: Image(
                    image: image,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => markCoverFailed(),
                      );
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ),
          ],
          if (details.text case final text?) ...[
            const SizedBox(height: 12),
            DescriptionText(
              text: text,
              style: style(),
              linkColor: libraryLinkColor(colors),
              selectionColor: colors.selectedBg.withAlpha(160),
              length: details.length,
              onSeek: widget.onSeek,
            ),
          ],
        ],
      ),
    );
  }
}

/// Narrower than this, a phone's artists and albums are a page of their own
/// beside the tracks, not a pane taking a third of the width.
const double pagedBelow = 600;

/// Which page [BrowsePages] shows, for what picks something there to turn it
/// to the tracks.
class Pager {
  BrowsePagesState? _state;

  /// The page shown, or null with none (or the panes side by side).
  int? get shown => _state?._shown;

  /// Turns to [page]: 0 the artists and albums, 1 the tracks.
  void show(int page) => _state?._settle(page);

  /// Turns to the page after the one shown, for what a pick there narrows.
  void advance() => _state?._advance();
}

/// The artists and albums, and the tracks, as two pages to swipe between, under
/// a header that says what is picked and jumps to either. It is not a
/// scrollable: the tracks move between this and the side-by-side panes (their
/// table keeps its state by a global key) and a scrollable parent they leave
/// breaks the semantics of the table's own scrolling.
class BrowsePages extends StatefulWidget {
  const BrowsePages({
    required this.pager,
    required this.colors,
    required this.pages,
    required this.labels,
    super.key,
  });

  final Pager pager;
  final PlEditConfig colors;

  /// The pages, the last of them the tracks, which it opens on.
  final List<Widget> pages;

  /// What each page's tab says: what is picked on it, or what it lists.
  final List<String> labels;

  @override
  State<BrowsePages> createState() => BrowsePagesState();
}

class BrowsePagesState extends State<BrowsePages>
    with SingleTickerProviderStateMixin {
  /// The page shown, 0 to 1, between two while it moves.
  late final AnimationController _page = AnimationController.unbounded(
    vsync: this,
    value: (widget.pages.length - 1).toDouble(),
  );

  @override
  void initState() {
    super.initState();
    widget.pager._state = this;
  }

  @override
  void didUpdateWidget(BrowsePages old) {
    super.didUpdateWidget(old);
    widget.pager._state = this;
    // A page gone (the albums, with one album) leaves the last one shown.
    final count = widget.pages.length;
    if (old.pages.length != count) {
      final onLast = _page.value.round() >= old.pages.length - 1;
      _page.value = onLast
          ? (count - 1).toDouble()
          : min(_page.value, (count - 1).toDouble());
    }
  }

  @override
  void dispose() {
    if (widget.pager._state == this) widget.pager._state = null;
    _page.dispose();
    super.dispose();
  }

  int get _shown => _page.value.round();

  void _advance() => _settle(min(_shown + 1, widget.pages.length - 1));

  void _settle(int page) => unawaited(
    _page.animateTo(
      page.toDouble(),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedBuilder(
          animation: _page,
          builder: (context, _) => Row(
            children: [
              for (final (i, label) in widget.labels.indexed)
                _tab(
                  key: i == widget.pages.length - 1
                      ? "library-page-tracks"
                      : i == 0
                      ? "library-page-browse"
                      : "library-page-$i",
                  text: label,
                  on: _shown == i,
                  index: i,
                ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragUpdate: (details) {
                  if (width <= 0) return;
                  _page.value = (_page.value - details.delta.dx / width).clamp(
                    0.0,
                    (widget.pages.length - 1).toDouble(),
                  );
                },
                onHorizontalDragEnd: (details) {
                  final flick = -(details.primaryVelocity ?? 0);
                  _settle(
                    flick.abs() > 300
                        ? (flick > 0 ? _page.value.ceil() : _page.value.floor())
                        : _shown,
                  );
                },
                child: ClipRect(
                  child: AnimatedBuilder(
                    animation: _page,
                    builder: (context, _) => Stack(
                      fit: StackFit.expand,
                      children: [
                        for (final (i, page) in widget.pages.indexed)
                          Transform.translate(
                            offset: Offset((i - _page.value) * width, 0),
                            child: page,
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _tab({
    required String key,
    required String text,
    required bool on,
    required int index,
  }) {
    final colors = widget.colors;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          key: ValueKey(key),
          behavior: HitTestBehavior.opaque,
          onTap: () => _settle(index),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: on ? colors.normal : colors.normal.withAlpha(60),
                  width: on ? 2 : 1,
                ),
              ),
            ),
            child: SizedBox(
              height: compactTarget,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    text,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: on ? colors.normal : colors.normal.withAlpha(160),
                      fontWeight: on ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Details sheet of several selected rows: one page of details each, to
/// swipe through, with which of them is shown under them.
class _DetailsPages extends StatefulWidget {
  const _DetailsPages({
    required this.colors,
    required this.initial,
    required this.pages,
    required this.height,
  });

  final PlEditConfig colors;
  final int initial;
  final List<Widget> pages;
  final double height;

  @override
  State<_DetailsPages> createState() => _DetailsPagesState();
}

class _DetailsPagesState extends State<_DetailsPages> {
  late final PageController _controller = PageController(
    initialPage: widget.initial,
  );
  late int _page = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int page) => unawaited(
    _controller.animateToPage(
      page,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final count = widget.pages.length;
    final l = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: widget.height - compactTarget,
          child: PageView(
            key: const ValueKey("library-details-pages"),
            controller: _controller,
            onPageChanged: (page) => setState(() => _page = page),
            children: widget.pages,
          ),
        ),
        SizedBox(
          height: compactTarget,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: _page > 0 ? () => _go(_page - 1) : null,
                color: colors.normal,
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                l.mlDetailsPage(_page + 1, count),
                key: const ValueKey("library-details-page"),
                style: TextStyle(color: colors.normal),
              ),
              IconButton(
                onPressed: _page < count - 1 ? () => _go(_page + 1) : null,
                color: colors.normal,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
