import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;
import "package:window_dock/window_dock.dart";

import "../generated/library_browser_localizations.dart";
import "../widgets/cover_grid.dart";

import "library_view_columns.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_touch.dart";

/// A row of a panel the arrow keys move through: whether it is picked, and
/// picking it.
typedef PaneRow = ({bool selected, VoidCallback pick});

/// Outlines [child] when the arrow keys act on it, and makes it the one they
/// act on when it is pressed.
class PaneFocus extends StatelessWidget {
  const PaneFocus({
    required this.id,
    required this.focus,
    required this.onFocus,
    required this.colors,
    required this.child,
    super.key,
  });

  final String id;

  /// The panel that has the focus.
  final String focus;
  final ValueChanged<String> onFocus;
  final PlEditConfig colors;
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => onFocus(id),
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        // The highlight color, two pixels thick, so that it shows on any
        // skin.
        border: focus == id
            ? Border.all(color: colors.selectedBg, width: 2)
            : null,
      ),
      child: child,
    ),
  );
}

/// How a split panel is sorted: by [column] (0 the names, then each count),
/// ascending or not.
@immutable
class PanelSort {
  const PanelSort(this.column, {this.ascending = true});

  final int column;
  final bool ascending;

  /// What it is when it was not chosen: by name.
  static const byName = PanelSort(0);

  /// The sort after the heading of [column] was clicked: the first click
  /// sorts by it (names from A, counts from the most), the next reverses.
  PanelSort click(int clicked) => clicked == column
      ? PanelSort(column, ascending: !ascending)
      : PanelSort(clicked, ascending: clicked == 0);

  @override
  bool operator ==(Object other) =>
      other is PanelSort &&
      other.column == column &&
      other.ascending == ascending;

  @override
  int get hashCode => Object.hash(column, ascending);
}

/// The leading articles sorting skips: those of the language (see
/// `mediaLibrarySortArticles`) when [ignore] is on, else none.
List<String> sortArticlesOf(AppLocalizations l, {required bool ignore}) {
  // The key lives in the feature's own strings; the callers pass the app's
  // receiver, so the feature's is found by name.
  final l10n = lookupLibraryBrowserLocalizations(
    Locale(l.localeName.split("_").first),
  );
  return ignore
      ? [
          for (final a in l10n.mediaLibrarySortArticles.split(","))
            if (a.trim().isNotEmpty) a.trim().toLowerCase(),
        ]
      : const [];
}

/// How names are listed: with a leading article moved to the end when
/// [atEnd] (and [articles] is not empty), else as they are.
String Function(String name) nameDisplay(
  List<String> articles, {
  required bool atEnd,
}) => atEnd && articles.isNotEmpty
    ? (name) => MediaLibrary.displayName(name, articles)
    : (name) => name;

/// How names are shown below it (see [nameDisplay]); names as they are
/// where there is none.
class NameDisplayScope extends InheritedWidget {
  const NameDisplayScope({
    super.key,
    required this.display,
    required super.child,
  });

  final String Function(String name) display;

  /// [name] as it is shown here; an empty or missing one stays as it is.
  static String of(BuildContext context, String? name) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<NameDisplayScope>();
    if (name == null || name.isEmpty) return name ?? "";
    return scope?.display(name) ?? name;
  }

  @override
  bool updateShouldNotify(NameDisplayScope old) => display != old.display;
}

/// [items] ordered as [sort] says: by [name], or by one of the [numbers]
/// (counts, a year) with the missing ones last either way, ties by name.
List<T> sortedItems<T>(
  List<T> items,
  PanelSort? sort,
  String Function(T item) name,
  List<int?> Function(T item) numbers, {
  List<String> articles = const [],
}) {
  final by = sort ?? PanelSort.byName;
  int byName(T a, T b) => MediaLibrary.sortKey(
    name(a),
    articles,
  ).compareTo(MediaLibrary.sortKey(name(b), articles));
  int compare(T a, T b) {
    if (by.column == 0) return byName(a, b) * (by.ascending ? 1 : -1);
    final x = numbers(a)[by.column - 1];
    final y = numbers(b)[by.column - 1];
    if (x == null && y == null) return byName(a, b);
    if (x == null) return 1;
    if (y == null) return -1;
    final order = x.compareTo(y) * (by.ascending ? 1 : -1);
    return order != 0 ? order : byName(a, b);
  }

  return [...items]..sort(compare);
}

/// What the split layout lists: the artists with their counts, and the
/// albums of those picked with theirs.
class MusicStats {
  const MusicStats({
    required this.artists,
    required this.albums,
    required this.trackCount,
  });

  /// Each artist with how many albums and tracks it has.
  final List<({String name, int albums, int tracks})> artists;

  /// Each album of the artists picked with its track count and year.
  final List<({String name, int tracks, int? year})> albums;

  /// How many tracks all of this is of.
  final int trackCount;

  /// The stats of [tracks], the albums being those of [picked] artists. The
  /// artists whose lowercased name is in [hidden] are not listed.
  factory MusicStats.of(
    List<TrackTags> tracks,
    Set<String> picked, {
    bool parseCollaborators = false,
    bool splitAmpersands = false,
    Set<String> hidden = const {},
  }) {
    // Artists that differ only by capitalization are one, labeled by the
    // spelling with the most tracks.
    final spellings = <String, Map<String, int>>{};
    final pickedKeys = {for (final name in picked) name.toLowerCase()};
    final albumsOf = <String, Set<String>>{};
    final tracksOf = <String, int>{};
    final albumTracks = <String, int>{};
    final albumYear = <String, int>{};
    for (final track in tracks) {
      final artists = MediaLibrary.artistNames(
        track.artist,
        parseCollaborators: parseCollaborators,
        splitAmpersands: splitAmpersands,
      );
      for (final name in artists) {
        final artist = name.toLowerCase();
        final counts = spellings.putIfAbsent(artist, () => {});
        counts[name] = (counts[name] ?? 0) + 1;
        tracksOf[artist] = (tracksOf[artist] ?? 0) + 1;
        if (track.album != null) {
          (albumsOf[artist] ??= {}).add(track.album!);
        }
      }
      final album = track.album;
      if (album != null &&
          (picked.isEmpty ||
              artists.any(
                (artist) => pickedKeys.contains(artist.toLowerCase()),
              ))) {
        albumTracks[album] = (albumTracks[album] ?? 0) + 1;
        if (track.year case final year?) {
          // The earliest the album's tracks say.
          albumYear[album] = min(albumYear[album] ?? year, year);
        }
      }
    }
    return MusicStats(
      artists: [
        for (final key in tracksOf.keys)
          if (!hidden.contains(key))
            (
              name: MediaLibrary.mostCommonSpelling(spellings[key]!)!,
              albums: albumsOf[key]?.length ?? 0,
              tracks: tracksOf[key]!,
            ),
      ],
      albums: [
        for (final name in albumTracks.keys)
          (name: name, tracks: albumTracks[name]!, year: albumYear[name]),
      ],
      trackCount: tracks.length,
    );
  }
}

/// Shows [message] in a small box under [child] when the pointer rests on it
/// (the library window has no tooltips of its own).
class HoverTip extends StatefulWidget {
  const HoverTip({
    super.key,
    required this.message,
    required this.colors,
    required this.child,
  });

  final String message;
  final PlEditConfig colors;
  final Widget child;

  /// How long the pointer rests before the tip shows.
  static const delay = Duration(milliseconds: 400);

  @override
  State<HoverTip> createState() => HoverTipState();
}

class HoverTipState extends State<HoverTip> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _show() {
    _timer?.cancel();
    _timer = Timer(HoverTip.delay, () {
      if (mounted) _portal.show();
    });
  }

  void _hide() {
    _timer?.cancel();
    if (_portal.isShowing) _portal.hide();
  }

  @override
  Widget build(BuildContext context) => CompositedTransformTarget(
    link: _link,
    child: MouseRegion(
      onEnter: (_) => _show(),
      onExit: (_) => _hide(),
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (overlay) {
          final tip = DecoratedBox(
            decoration: BoxDecoration(
              color: widget.colors.normalBg.withAlpha(255),
              border: Border.all(color: legible(widget.colors)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                widget.message,
                softWrap: false,
                style: TextStyle(
                  color: legible(widget.colors),
                  fontSize: 11,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          );
          // In a window of its own where there are such, so that it isn't cut
          // off at the edge of the library's window.
          if (appTooltipWindowsAvailable(context)) {
            return AppTooltipWindow(anchor: context, child: tip);
          }
          return CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 3),
            child: Align(
              alignment: Alignment.topLeft,
              child: IgnorePointer(child: tip),
            ),
          );
        },
        child: widget.child,
      ),
    ),
  );
}

/// The colour of text on the list's background: the skin's own when it
/// stands out from it, else black or white, whichever does.
Color legible(PlEditConfig colors) {
  double contrast(Color a, Color b) {
    final x = a.computeLuminance();
    final y = b.computeLuminance();
    return (max(x, y) + 0.05) / (min(x, y) + 0.05);
  }

  final background = colors.normalBg;
  for (final candidate in [colors.normal, colors.current]) {
    if (contrast(candidate, background) >= 4.5) return candidate;
  }
  return background.computeLuminance() > 0.4
      ? const Color(0xFF000000)
      : const Color(0xFFFFFFFF);
}

/// The colour of links in text on the list's background.
Color libraryLinkColor(PlEditConfig colors) {
  double contrast(Color a, Color b) {
    final x = a.computeLuminance();
    final y = b.computeLuminance();
    return (max(x, y) + 0.05) / (min(x, y) + 0.05);
  }

  for (final candidate in [colors.current, colors.selectedBg]) {
    if (contrast(candidate, colors.normalBg) >= 3) return candidate;
  }
  return legible(colors);
}

/// A covers layout's button: its covers half, and a little arrow on its
/// right that opens a slider for how big the covers are.
class CoverSplitButton extends StatefulWidget {
  const CoverSplitButton({
    super.key,
    required this.colors,
    required this.own,
    required this.label,
    required this.sizeLabel,
    required this.on,
    required this.size,
    required this.onSelect,
    required this.onSize,
  });

  final PlEditConfig colors;

  /// Which covers layout this button is for.
  final MusicLayout own;
  final String label;
  final String sizeLabel;
  final bool on;
  final double size;
  final VoidCallback onSelect;
  final ValueChanged<double> onSize;

  @override
  State<CoverSplitButton> createState() => CoverSplitButtonState();
}

class CoverSplitButtonState extends State<CoverSplitButton> {
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();

  void _toggle() {
    if (_portal.isShowing) {
      _portal.hide();
    } else {
      _portal.show();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final on = widget.on;
    final touch = Touch.of(context);
    const height = barButtonHeight;
    final tint = on ? colors.current : colors.normal;
    return CompositedTransformTarget(
      link: _link,
      child: TapRegion(
        groupId: this,
        onTapOutside: (_) => _portal.hide(),
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (context) => CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 3),
            child: Align(
              alignment: Alignment.topLeft,
              child: TapRegion(
                groupId: this,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: barRadius,
                    color: colors.normalBg.withAlpha(255),
                    border: Border.all(color: legible(colors)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: SizedBox(
                      width: touch ? 200 : 140,
                      height: touch ? touchButtonHeight : 14,
                      child: SizeSlider(
                        colors: colors,
                        value: widget.size,
                        min: CoverGrid.minTileWidth,
                        max: CoverGrid.maxTileWidth,
                        onChanged: widget.onSize,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: barRadius,
              color: on ? colors.selectedBg : colors.normalBg,
              border: Border.all(color: colors.normal.withAlpha(on ? 200 : 90)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _BarPart(
                  colors: colors,
                  onTap: widget.onSelect,
                  tip: widget.label,
                  width: barButtonWidth,
                  child: Icon(
                    layoutIcons[widget.own],
                    key: ValueKey("layout-button:${widget.own.name}"),
                    size: barIconSize,
                    color: tint,
                  ),
                ),
                SizedBox(
                  height: height,
                  child: ColoredBox(
                    color: colors.normal.withAlpha(90),
                    child: const SizedBox(width: 1),
                  ),
                ),
                _BarPart(
                  colors: colors,
                  onTap: _toggle,
                  tip: widget.sizeLabel,
                  width: barButtonWidth * 0.7,
                  child: Icon(
                    Icons.arrow_drop_down,
                    key: ValueKey("cover-size-toggle:${widget.own.name}"),
                    size: barIconSize,
                    color: tint,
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

/// A horizontal slider in the list's colors: drag the knob, or press on the
/// line, to a value between [min] and [max].
class SizeSlider extends StatelessWidget {
  const SizeSlider({
    super.key,
    required this.colors,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final PlEditConfig colors;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const knob = 8.0;
      final room = box.maxWidth - knob < 1 ? 1.0 : box.maxWidth - knob;
      final fraction = ((value - min) / (max - min)).clamp(0.0, 1.0);
      void set(double x) => onChanged(
        (min + ((x - knob / 2) / room).clamp(0.0, 1.0) * (max - min))
            .roundToDouble(),
      );
      return MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) => set(event.localPosition.dx),
          onPointerMove: (event) => set(event.localPosition.dx),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              SizedBox(
                height: 2,
                width: double.infinity,
                child: ColoredBox(color: colors.normal.withAlpha(120)),
              ),
              Positioned(
                left: fraction * room,
                child: SizedBox(
                  width: knob,
                  height: 12,
                  child: ColoredBox(color: colors.current),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// What the layout buttons are for.
enum LayoutKind { music, books, podcasts, movies, shows }

/// The buttons that choose how music is laid out.
class LayoutButtons extends StatelessWidget {
  const LayoutButtons({
    super.key,
    required this.colors,
    required this.localizations,
    required this.layout,
    required this.onLayout,
    // Every layout but the covers-only one, which is for movies alone.
    this.layouts = const [
      MusicLayout.drill,
      MusicLayout.browser,
      MusicLayout.split,
      MusicLayout.tracks,
      MusicLayout.covers,
    ],
    this.kind = LayoutKind.music,
    this.coverSize,
    this.onCoverSize,
    this.onPicked,
  });

  /// These buttons for the View sheet: one labeled row for each layout, and
  /// [onPicked] called after one was picked.
  LayoutButtons.forSheet(
    LayoutButtons buttons,
    VoidCallback this.onPicked, {
    super.key,
  }) : colors = buttons.colors,
       localizations = buttons.localizations,
       layout = buttons.layout,
       onLayout = buttons.onLayout,
       layouts = buttons.layouts,
       kind = buttons.kind,
       coverSize = buttons.coverSize,
       onCoverSize = buttons.onCoverSize;

  final PlEditConfig colors;
  final AppLocalizations localizations;
  final MusicLayout layout;

  /// In the View sheet: called after a layout was picked, to close it.
  final VoidCallback? onPicked;

  /// The layouts there is a button for.
  final List<MusicLayout> layouts;

  /// What is laid out, which words the tooltips.
  final LayoutKind kind;

  /// How wide the covers are, and called with a new width from the slider
  /// beside the covers button (none without).
  final double? coverSize;
  final ValueChanged<double>? onCoverSize;
  final ValueChanged<MusicLayout> onLayout;

  /// What a layout is called. The names live in the feature's own strings;
  /// the labels are built without a context, so the feature's receiver is
  /// looked up by name.
  String labelOf(MusicLayout own) => switch (own) {
    MusicLayout.drill => _featureStrings.mlLayoutDrill,
    MusicLayout.tracks => switch (kind) {
      LayoutKind.movies => _featureStrings.mlLayoutMovies,
      LayoutKind.shows ||
      LayoutKind.podcasts => _featureStrings.mlLayoutEpisodes,
      LayoutKind.books => _featureStrings.mlLayoutParts,
      _ => _featureStrings.mlLayoutTracks,
    },
    MusicLayout.browser => switch (kind) {
      LayoutKind.books => _featureStrings.mlLayoutBooksList,
      LayoutKind.podcasts => _featureStrings.mlLayoutPodcastsList,
      LayoutKind.shows => _featureStrings.mlLayoutShowsList,
      _ => _featureStrings.mlLayoutBrowser,
    },
    MusicLayout.split => switch (kind) {
      LayoutKind.books => _featureStrings.mlLayoutBooksSplit,
      LayoutKind.shows => _featureStrings.mlLayoutShowsSplit,
      LayoutKind.movies => _featureStrings.mlLayoutMovieCategories,
      _ => _featureStrings.mlLayoutSplit,
    },
    MusicLayout.covers => switch (kind) {
      LayoutKind.books => _featureStrings.mlLayoutBookCovers,
      LayoutKind.podcasts => _featureStrings.mlLayoutPodcastCovers,
      LayoutKind.movies => _featureStrings.mlLayoutMovieCovers,
      LayoutKind.shows => _featureStrings.mlLayoutShowCovers,
      LayoutKind.music => _featureStrings.mlLayoutCovers,
    },
    // Only movies offer it, so its name needs no switch on the kind.
    MusicLayout.coversOnly => _featureStrings.mlLayoutMovieCoversOnly,
  };

  /// The Media Library's own strings, looked up from the app's
  /// localizations: the labels are built without a context, so the feature's
  /// receiver is found by name.
  LibraryBrowserLocalizations get _featureStrings =>
      lookupLibraryBrowserLocalizations(
        Locale(localizations.localeName.split("_").first),
      );

  @override
  Widget build(BuildContext context) {
    if (onPicked != null) return SheetLayouts(this);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, own) in [
          for (final candidate in [
            MusicLayout.tracks,
            MusicLayout.drill,
            MusicLayout.browser,
            MusicLayout.split,
            MusicLayout.covers,
            MusicLayout.coversOnly,
          ])
            if (layouts.contains(candidate)) candidate,
        ].indexed) ...[
          if (i > 0) const SizedBox(width: 2),
          if ((own == MusicLayout.covers || own == MusicLayout.coversOnly) &&
              onCoverSize != null)
            CoverSplitButton(
              colors: colors,
              own: own,
              label: labelOf(own),
              sizeLabel: _featureStrings.mlCoverSize,
              on: layout == own,
              size: coverSize ?? CoverGrid.defaultTileWidth,
              onSelect: () => onLayout(own),
              onSize: onCoverSize!,
            )
          else
            _LayoutButton(
              colors: colors,
              own: own,
              label: labelOf(own),
              on: layout == own,
              onTap: () => onLayout(own),
            ),
        ],
      ],
    );
  }
}

/// One of the layout buttons.
class _LayoutButton extends StatelessWidget {
  const _LayoutButton({
    required this.colors,
    required this.own,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final PlEditConfig colors;
  final MusicLayout own;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: HoverTip(
        message: label,
        colors: colors,
        child: Tap(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: DecoratedBox(
            key: ValueKey("layout-button:${own.name}"),
            decoration: BoxDecoration(
              borderRadius: barRadius,
              color: on ? colors.selectedBg : colors.normalBg,
              border: Border.all(
                color: colors.normal.withAlpha(on ? 200 : 90),
              ),
            ),
            child: SizedBox(
              width: barButtonWidth,
              height: barButtonHeight,
              child: Center(
                child: Icon(
                  layoutIcons[own],
                  size: barIconSize,
                  color: on ? colors.current : colors.normal,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A half of the covers button: its icon, and the tip that says what it does.
class _BarPart extends StatelessWidget {
  const _BarPart({
    required this.colors,
    required this.onTap,
    required this.tip,
    required this.width,
    required this.child,
  });

  final PlEditConfig colors;
  final VoidCallback onTap;
  final String tip;
  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => HoverTip(
    message: tip,
    colors: colors,
    child: Tap(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: barButtonHeight,
        child: Center(child: child),
      ),
    ),
  );
}
