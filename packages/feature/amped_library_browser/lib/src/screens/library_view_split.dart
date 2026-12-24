import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";

import "../generated/library_browser_localizations.dart";
import "../widgets/empty_space_menu.dart";
import "../widgets/select_area.dart";
import "library_view_chrome.dart";
import "library_view_columns.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_podcast.dart";
import "library_view_toolbar.dart";
import "library_view_touch.dart";

/// What one panel of the split layout lists.
class PanelSpec {
  const PanelSpec({
    required this.id,
    required this.heading,
    required this.counts,
    required this.rows,
    required this.sort,
    required this.onSort,
    this.grid,
    this.space,
    this.keys = const [],
  });

  /// A grid of covers shown in place of the rows (null: the rows).
  final Widget? grid;

  /// This panel with [grid] in place of its rows.
  PanelSpec withGrid(Widget grid) => PanelSpec(
    id: id,
    heading: heading,
    counts: counts,
    rows: rows,
    sort: sort,
    onSort: onSort,
    grid: grid,
    space: space,
    keys: keys,
  );

  /// The `PanelKeys` key of the panel and the menu of its empty space; null
  /// for a panel without artwork.
  final ({String key, VoidCallback? onMenu})? space;

  /// This panel with [space] for its empty space.
  PanelSpec withSpace(({String key, VoidCallback? onMenu}) space) => PanelSpec(
    id: id,
    heading: heading,
    counts: counts,
    rows: rows,
    sort: sort,
    onSort: onSort,
    grid: grid,
    space: space,
    keys: keys,
  );

  /// The name each of [rows] picks, in order; null for the row for all.
  final List<String?> keys;

  /// Names the panel, to keep how it is sorted.
  final String id;

  /// The heading of the names column, and of each count column.
  final String heading;
  final List<String> counts;
  final List<SplitRow> rows;

  /// How it is sorted, and called with the column of a heading clicked.
  final PanelSort sort;
  final ValueChanged<int> onSort;
}

/// The split layout: panels side by side, each with the counts of what is in
/// it, above the tracks ([bottom]); the bar between them is dragged to give
/// the panels more or less room, and the bars between the panels to give one
/// more of the width and the next less.
class SplitPanels extends StatelessWidget {
  const SplitPanels({
    super.key,
    required this.skin,
    required this.colors,
    required this.panels,
    required this.weights,
    required this.onWeights,
    required this.fraction,
    required this.onMoved,
    required this.bottom,
    required this.focus,
    required this.onFocus,
    required this.scrollOf,
    required this.keyOf,
    this.cover,
  });

  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final List<PanelSpec> panels;

  /// A grid of covers in place of the panels.
  final Widget? cover;

  /// The key of a panel, which keeps it when it is moved in the tree.
  final Key Function(String panel) keyOf;

  /// The panel the arrow keys act on, called when one is pressed, and how
  /// each panel scrolls.
  final String focus;
  final ValueChanged<String> onFocus;
  final ScrollController Function(String panel) scrollOf;

  /// The share of the width each panel has (null: equal), and called with
  /// the share the bar after panel `i` moved by and the width it was of.
  final List<double>? weights;
  final void Function(
    int divider,
    double moved,
    double width,
    List<double> leasts,
  )
  onWeights;

  /// The height of the whole, the share of it the panels have, and called
  final double fraction;
  final ValueChanged<double> onMoved;

  /// The tracks.
  final Widget bottom;

  /// The least the panels and the tracks keep of the height, and a panel of
  /// the width. (In a window too small for both, each gets what it can.)
  static const double leastPanels = 60;
  static const double leastTracks = 96;

  /// The least width of [panel]: room for its counts and a little of the
  /// names.
  static double leastWidthOf(PanelSpec panel, {bool touch = false}) =>
      leastNames + cellGap * 2 + countsShown(panel, touch: touch) * countWidth;

  /// How many of the counts of [panel] show: on a touch screen the last of
  /// several (the tracks, the parts) is left out, there being little room.
  static int countsShown(PanelSpec panel, {required bool touch}) =>
      touch && panel.counts.length > 1
      ? panel.counts.length - 1
      : panel.counts.length;
  static const double leastNames = 40;

  /// The widths of panels that share [available] by [shares], each at least
  /// its [leasts] (when they all cannot have that, in proportion to it).
  static List<double> fit(
    List<double> shares,
    double available,
    List<double> leasts,
  ) {
    final leastTotal = leasts.fold(0.0, (sum, w) => sum + w);
    if (leastTotal >= available) {
      return [
        for (final w in leasts)
          leastTotal == 0 ? 0 : w / leastTotal * available,
      ];
    }
    // Those under their least get it; the others share the rest.
    final widths = [for (final share in shares) share * available];
    final fixed = <int>{};
    var changed = true;
    while (changed) {
      changed = false;
      final free = [
        for (var i = 0; i < widths.length; i++)
          if (!fixed.contains(i)) i,
      ];
      final room = available - fixed.fold(0.0, (sum, i) => sum + leasts[i]);
      final freeShare = free.fold(0.0, (sum, i) => sum + shares[i]);
      for (final i in free) {
        final w = freeShare == 0 ? 0.0 : shares[i] / freeShare * room;
        if (w < leasts[i]) {
          fixed.add(i);
          changed = true;
        }
      }
      if (!changed) {
        for (final i in free) {
          widths[i] = freeShare == 0 ? 0.0 : shares[i] / freeShare * room;
        }
      }
    }
    for (final i in fixed) {
      widths[i] = leasts[i];
    }
    return widths;
  }

  /// The share of the width each of [count] panels has: [saved] if it fits,
  /// else equal shares.
  static List<double> sharesOf(List<double>? saved, int count) {
    if (saved != null &&
        saved.length == count &&
        saved.every((share) => share > 0)) {
      final total = saved.fold(0.0, (sum, share) => sum + share);
      return [for (final share in saved) share / total];
    }
    return List.filled(count, 1 / count);
  }

  /// Narrower than this, the panels are stacked, not side by side.
  static const double narrowBelow = 600;

  /// By touch, narrower than this the panels are stacked; a small window
  /// (a phone's, or one among others on a tablet) keeps two side by side, each
  /// with the whole of the room above the tracks, not a row or two.
  static const double touchStackedBelow = 320;

  /// How many rows of a panel show by touch in a window under [narrowBelow]
  /// wide, the half row saying there is more: in a tall window, and in a
  /// short one.
  static const double touchRowsTall = 5.5;
  static const double touchRowsShort = 3.5;

  /// How tall a row of a panel is by touch: a line, and a little more with
  /// a picture in it.
  static double paneRowHeight(BuildContext context, {bool covers = false}) {
    final short = Touch.maybeOf(context)?.short ?? false;
    final line = short ? shortRowHeight : touchRowHeight;
    return covers ? line + 4 : line;
  }

  /// Whether the rows of [panels] have pictures.
  static bool hasCovers(List<PanelSpec> panels) =>
      panels.any((panel) => panel.rows.any((row) => row.leading != null));

  /// Whether panels stack in a window [width] wide.
  static bool stackedAt(double width, int count, {required bool touch}) =>
      count > 1 && width < (touch ? touchStackedBelow : narrowBelow);

  @override
  Widget build(BuildContext context) {
    final dividerWidth = dividerWidthOf(context);
    final touch = Touch.of(context);
    // A small touch window gives the panels the height of a few rows, not a
    // share of the window, which the tracks need.
    final small = touch ? headerHeightOf(context) : null;
    final rowHeight = touch
        ? paneRowHeight(context, covers: hasCovers(panels))
        : null;
    return LayoutBuilder(
      builder: (context, box) {
        final fixed =
            small != null && rowHeight != null && box.maxWidth < narrowBelow
            ? small +
                  rowHeight *
                      (box.maxHeight < 600 ? touchRowsShort : touchRowsTall)
            : null;
        final height = box.maxHeight;
        final stacked = stackedAt(box.maxWidth, panels.length, touch: touch);
        // Neither side keeps less than its least: in a window too small for
        // both, the tracks have a little more than half.
        final tracksLeast = min(leastTracks, height * 0.55);
        final panelsLeast = min(
          leastPanels,
          max(0.0, height - tracksLeast - dividerWidth),
        );
        final room = max(panelsLeast, height - dividerWidth - tracksLeast);
        // Panels stacked one above the other need room for each: they take the
        // share of all of them side by side, up to most of the window.
        final share = stacked ? min(0.7, fraction * panels.length) : fraction;
        final double top =
            (fixed == null
                    ? share * height
                    : (stacked ? fixed * panels.length : fixed))
                .clamp(
                  panelsLeast,
                  fixed == null
                      ? room
                      : max(panelsLeast, min(room, height * 0.6)),
                )
                .toDouble();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: top,
              child:
                  cover ??
                  LayoutBuilder(
                    builder: (context, row) {
                      // Too narrow for panels side by side: one above the other.
                      if (stackedAt(
                        row.maxWidth,
                        panels.length,
                        touch: touch,
                      )) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (i, panel) in panels.indexed) ...[
                              if (i > 0)
                                SizedBox(
                                  height: 1,
                                  child: ColoredBox(
                                    color: colors.normal.withAlpha(90),
                                  ),
                                ),
                              Expanded(
                                child: SplitPanelBody(
                                  skin: skin,
                                  colors: colors,
                                  panel: panel,
                                  focus: focus,
                                  onFocus: onFocus,
                                  keyOf: keyOf,
                                  scrollOf: scrollOf,
                                  rowHeight: rowHeight,
                                ),
                              ),
                            ],
                          ],
                        );
                      }
                      final available = max(
                        0.0,
                        row.maxWidth - dividerWidth * (panels.length - 1),
                      );
                      final shares = sharesOf(weights, panels.length);
                      final leasts = [
                        for (final panel in panels)
                          leastWidthOf(panel, touch: Touch.of(context)),
                      ];
                      final widths = fit(shares, available, leasts);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, panel) in panels.indexed) ...[
                            if (i > 0)
                              PaneDivider(
                                color: colors.normal,
                                // By how far it moved, not to where it is now:
                                // several moves can arrive before the next build.
                                onDrag: (dx) =>
                                    onWeights(i - 1, dx, available, leasts),
                              ),
                            SizedBox(
                              width: widths[i],
                              child: SplitPanelBody(
                                skin: skin,
                                colors: colors,
                                panel: panel,
                                focus: focus,
                                onFocus: onFocus,
                                keyOf: keyOf,
                                scrollOf: scrollOf,
                                rowHeight: rowHeight,
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
            ),
            HorizontalDivider(
              color: colors.normal,
              // A height of a few rows is not dragged.
              onDrag: (dy) {
                if (fixed == null) onMoved(dy / height);
              },
            ),
            Expanded(child: bottom),
          ],
        );
      },
    );
  }
}

/// The panels of the split layout of music: the artists with their album and
/// track counts, and the albums of those picked with their year and tracks.
List<PanelSpec> musicPanels(
  AppLocalizations l,
  MusicStats stats, {
  required Map<String, PanelSort> sorts,
  required void Function(String panel, int column) onSort,
  required Set<String> artists,
  required Set<String> albums,
  required VoidCallback onAll,
  required void Function(String artist, List<String> listed) onArtist,
  required void Function(String album, List<String> listed) onAlbum,
  required VoidCallback onAllAlbums,
  required void Function(String panel, String name) onMenu,
  bool shows = false,
  Map<String, DateTime?>? showDates,
  Map<String, int>? unwatchedShows,
  Map<String, int>? unwatchedSeasons,
  List<String> articles = const [],
  String Function(String name)? display,
  Widget? Function(String name)? artistCover,
  Widget? Function(String name)? albumCover,
}) {
  // The strings belong to the feature's own catalog; the callers only hold
  // the app's receiver, so the feature's is looked up by name.
  final l10n = lookupLibraryBrowserLocalizations(
    Locale(l.localeName.split("_").first),
  );
  final show = display ?? (String name) => name;
  // A right-click picks the row (when it is not picked) and opens the menu
  // for all it stands for.
  VoidCallback menu(
    String panel,
    String name,
    bool picked,
    VoidCallback pick,
  ) => () {
    if (!picked) pick();
    onMenu(panel, name);
  };
  final artistSort = sorts["artists"] ?? PanelSort.byName;
  final albumSort = sorts["albums"] ?? PanelSort.byName;
  var listedArtists = sortedItems(
    stats.artists,
    artistSort,
    (a) => a.name,
    (a) => [a.albums, a.tracks],
    articles: articles,
  );
  // The shows the most recent first, until a heading says otherwise.
  if (showDates != null && sorts["artists"] == null) {
    listedArtists = [...listedArtists]
      ..sort((a, b) {
        final x = showDates[a.name];
        final y = showDates[b.name];
        if (x == null && y == null) return 0;
        if (x == null) return 1;
        if (y == null) return -1;
        return y.compareTo(x);
      });
  }
  final listedAlbums = sortedItems(
    stats.albums,
    albumSort,
    (a) => a.name,
    (a) => [a.year, a.tracks],
    articles: articles,
  );
  final artistNames = [for (final a in listedArtists) a.name];
  final albumNames = [for (final a in listedAlbums) a.name];
  return [
    PanelSpec(
      id: "artists",
      keys: [null, ...artistNames],
      heading: shows ? l10n.mlColumnShow : l10n.mlColumnArtist,
      counts: [
        shows ? l10n.mlColumnSeasons : l10n.mlColumnAlbums,
        shows ? l10n.mlColumnEpisodes : l10n.mlColumnTracks,
      ],
      sort: artistSort,
      onSort: (column) => onSort("artists", column),
      rows: [
        SplitRow(
          l10n.mlAllWithCount(
            shows
                ? l10n.mlShowCount(artistNames.length)
                : l10n.mlArtistCount(artistNames.length),
          ),
          [
            "${stats.artists.fold(0, (sum, a) => sum + a.albums)}",
            "${stats.trackCount}",
          ],
          artists.isEmpty && albums.isEmpty,
          onAll,
          menu("artists", "", artists.isEmpty && albums.isEmpty, onAll),
        ),
        for (final artist in listedArtists)
          SplitRow(
            show(artist.name),
            [
              "${artist.albums}",
              unwatchedShows == null
                  ? "${artist.tracks}"
                  : "${(unwatchedShows[artist.name] ?? 0) == 0 ? "✓" : unwatchedShows[artist.name]} (${artist.tracks})",
            ],
            artists.contains(artist.name),
            () => onArtist(artist.name, artistNames),
            menu(
              "artists",
              artist.name,
              artists.contains(artist.name),
              () => onArtist(artist.name, artistNames),
            ),
            artistCover?.call(artist.name),
          ),
      ],
    ),
    PanelSpec(
      id: "albums",
      keys: [null, ...albumNames],
      heading: shows ? l10n.mlColumnSeason : l10n.mlColumnAlbum,
      counts: [
        l10n.mlColumnYear,
        shows ? l10n.mlColumnEpisodes : l10n.mlColumnTracks,
      ],
      sort: albumSort,
      onSort: (column) => onSort("albums", column),
      rows: [
        SplitRow(
          l10n.mlAllWithCount(
            shows
                ? l10n.mlSeasonCount(albumNames.length)
                : l10n.mlAlbumCount(albumNames.length),
          ),
          ["", "${stats.albums.fold(0, (sum, a) => sum + a.tracks)}"],
          albums.isEmpty,
          onAllAlbums,
          menu("albums", "", albums.isEmpty, onAllAlbums),
        ),
        for (final album in listedAlbums)
          SplitRow(
            show(album.name),
            [
              "${album.year ?? ""}",
              unwatchedSeasons == null
                  ? "${album.tracks}"
                  : "${(unwatchedSeasons[album.name] ?? 0) == 0 ? "✓" : unwatchedSeasons[album.name]} (${album.tracks})",
            ],
            albums.contains(album.name),
            () => onAlbum(album.name, albumNames),
            menu(
              "albums",
              album.name,
              albums.contains(album.name),
              () => onAlbum(album.name, albumNames),
            ),
            albumCover?.call(album.name),
          ),
      ],
    ),
  ];
}

/// The panels of the split layout of movies: the categories (genres) and the
/// server's playlists, each with how many movies it has.
List<PanelSpec> moviePanels(
  AppLocalizations l,
  List<TrackTags> movies,
  Map<String, List<String>> playlists, {
  required Map<String, PanelSort> sorts,
  required void Function(String panel, int column) onSort,
  required Set<String> categories,
  required Set<String> lists,
  required void Function(String name, List<String> listed) onCategory,
  required VoidCallback onAllCategories,
  required void Function(String name, List<String> listed) onList,
  required VoidCallback onAllLists,
  required void Function(List<String> paths) onMenu,
}) {
  // The strings belong to the feature's own catalog; the callers only hold
  // the app's receiver, so the feature's is looked up by name.
  final l10n = lookupLibraryBrowserLocalizations(
    Locale(l.localeName.split("_").first),
  );
  final byGenre = <String, List<String>>{};
  for (final movie in movies) {
    for (final genre in movie.genres) {
      (byGenre[genre] ??= []).add(movie.path);
    }
  }
  final known = {for (final movie in movies) movie.path};
  final byList = {
    for (final entry in playlists.entries)
      entry.key: [
        for (final path in entry.value)
          if (known.contains(path)) path,
      ],
  };
  final categorySort = sorts["categories"] ?? PanelSort.byName;
  final listSort = sorts["lists"] ?? PanelSort.byName;
  final listedCategories = sortedItems(
    byGenre.keys.toList(),
    categorySort,
    (name) => name,
    (name) => [byGenre[name]!.length],
  );
  final listedLists = sortedItems(
    byList.keys.toList(),
    listSort,
    (name) => name,
    (name) => [byList[name]!.length],
  );
  SplitRow row(
    String name,
    List<String> paths,
    bool picked,
    VoidCallback pick,
  ) => SplitRow(name, ["${paths.length}"], picked, pick, () {
    if (!picked) pick();
    onMenu(paths);
  });
  return [
    PanelSpec(
      id: "categories",
      keys: [null, ...listedCategories],
      heading: l10n.mlColumnCategory,
      counts: [l10n.mlColumnMovies],
      sort: categorySort,
      onSort: (column) => onSort("categories", column),
      rows: [
        row(
          l10n.mlAllWithCount(l10n.mlCategoryCount(listedCategories.length)),
          [for (final movie in movies) movie.path],
          categories.isEmpty,
          onAllCategories,
        ),
        for (final name in listedCategories)
          row(
            name,
            byGenre[name]!,
            categories.contains(name),
            () => onCategory(name, listedCategories),
          ),
      ],
    ),
    PanelSpec(
      id: "lists",
      keys: [null, ...listedLists],
      heading: l10n.mlColumnPlaylist,
      counts: [l10n.mlColumnMovies],
      sort: listSort,
      onSort: (column) => onSort("lists", column),
      rows: [
        row(
          l10n.mlAllWithCount(l10n.mlPlaylistCount(listedLists.length)),
          [for (final movie in movies) movie.path],
          lists.isEmpty,
          onAllLists,
        ),
        for (final name in listedLists)
          row(
            name,
            byList[name]!,
            lists.contains(name),
            () => onList(name, listedLists),
          ),
      ],
    ),
  ];
}

/// What the split layout of audiobooks lists: the authors, the series of
/// those picked, and the books of those, with counts.
class BookStats {
  const BookStats({
    required this.authors,
    required this.series,
    required this.books,
    required this.partCount,
  });

  /// Each author with how many books and parts.
  final List<({String name, int books, int parts})> authors;

  /// Each series of the authors picked with how many books.
  final List<({String name, int books})> series;

  /// Each book of the authors and series picked with how many parts and the
  /// year it came out.
  final List<({String name, int parts, int? year})> books;
  final int partCount;

  /// The stats of [parts], the series being those of the [authors] picked
  /// and the books those of the authors and [series] picked.
  factory BookStats.of(
    List<TrackTags> parts,
    Set<String> authors,
    Set<String> series,
  ) {
    final booksOf = <String, Set<String>>{};
    final partsOf = <String, int>{};
    final seriesBooks = <String, Set<String>>{};
    final bookParts = <String, int>{};
    final bookYear = <String, int>{};
    for (final part in parts) {
      final author = part.artist;
      final book = part.album;
      if (author != null) {
        partsOf[author] = (partsOf[author] ?? 0) + 1;
        if (book != null) (booksOf[author] ??= {}).add(book);
      }
      final byAuthor = authors.isEmpty || authors.contains(author);
      if (byAuthor && part.series != null && book != null) {
        (seriesBooks[part.series!] ??= {}).add(book);
      }
      if (byAuthor &&
          (series.isEmpty || series.contains(part.series)) &&
          book != null) {
        bookParts[book] = (bookParts[book] ?? 0) + 1;
        if (part.year case final year?) {
          bookYear[book] = min(bookYear[book] ?? year, year);
        }
      }
    }
    return BookStats(
      authors: [
        for (final name in partsOf.keys)
          (
            name: name,
            books: booksOf[name]?.length ?? 0,
            parts: partsOf[name]!,
          ),
      ],
      series: [
        for (final name in seriesBooks.keys)
          (name: name, books: seriesBooks[name]!.length),
      ],
      books: [
        for (final name in bookParts.keys)
          (name: name, parts: bookParts[name]!, year: bookYear[name]),
      ],
      partCount: parts.length,
    );
  }
}

/// The panels of the split layout of audiobooks: authors, their series, and
/// the books.
List<PanelSpec> bookPanelSpecs(
  AppLocalizations l,
  BookStats stats, {
  required Map<String, PanelSort> sorts,
  required void Function(String panel, int column) onSort,
  required Set<String> authors,
  required Set<String> series,
  required Set<String> books,
  required VoidCallback onAll,
  required void Function(String author, List<String> listed) onAuthor,
  required VoidCallback onAllSeries,
  required void Function(String series, List<String> listed) onSeries,
  required VoidCallback onAllBooks,
  required void Function(String book, List<String> listed) onBook,
  required void Function(String panel, String name) onMenu,
  List<String> articles = const [],
  String Function(String name)? display,
  Widget? Function(String name)? authorCover,
  Widget? Function(String name)? seriesCover,
  Widget? Function(String name)? bookCover,
}) {
  // The strings belong to the feature's own catalog; the callers only hold
  // the app's receiver, so the feature's is looked up by name.
  final l10n = lookupLibraryBrowserLocalizations(
    Locale(l.localeName.split("_").first),
  );
  final show = display ?? (String name) => name;
  VoidCallback menu(
    String panel,
    String name,
    bool picked,
    VoidCallback pick,
  ) => () {
    if (!picked) pick();
    onMenu(panel, name);
  };
  final authorSort = sorts["authors"] ?? PanelSort.byName;
  final seriesSort = sorts["series"] ?? PanelSort.byName;
  final bookSort = sorts["books"] ?? PanelSort.byName;
  final listedAuthors = sortedItems(
    stats.authors,
    authorSort,
    (a) => a.name,
    (a) => [a.books, a.parts],
    articles: articles,
  );
  final listedSeries = sortedItems(
    stats.series,
    seriesSort,
    (a) => a.name,
    (a) => [a.books],
    articles: articles,
  );
  final listedBooks = sortedItems(
    stats.books,
    bookSort,
    (a) => a.name,
    (a) => [a.year, a.parts],
    articles: articles,
  );
  final authorNames = [for (final a in listedAuthors) a.name];
  final seriesNames = [for (final s in listedSeries) s.name];
  final bookNames = [for (final b in listedBooks) b.name];
  return [
    PanelSpec(
      id: "authors",
      keys: [null, ...authorNames],
      heading: l10n.mlColumnAuthor,
      counts: [l10n.mlColumnBooks, l10n.mlColumnParts],
      sort: authorSort,
      onSort: (column) => onSort("authors", column),
      rows: [
        SplitRow(
          l10n.mlAllWithCount(l10n.mlAuthorCount(authorNames.length)),
          [
            "${stats.authors.fold(0, (sum, a) => sum + a.books)}",
            "${stats.partCount}",
          ],
          authors.isEmpty && series.isEmpty && books.isEmpty,
          onAll,
          menu(
            "authors",
            "",
            authors.isEmpty && series.isEmpty && books.isEmpty,
            onAll,
          ),
        ),
        for (final author in listedAuthors)
          SplitRow(
            show(author.name),
            ["${author.books}", "${author.parts}"],
            authors.contains(author.name),
            () => onAuthor(author.name, authorNames),
            menu(
              "authors",
              author.name,
              authors.contains(author.name),
              () => onAuthor(author.name, authorNames),
            ),
            authorCover?.call(author.name),
          ),
      ],
    ),
    PanelSpec(
      id: "series",
      keys: [null, ...seriesNames],
      heading: l10n.mlColumnSeries,
      counts: [l10n.mlColumnBooks],
      sort: seriesSort,
      onSort: (column) => onSort("series", column),
      rows: [
        SplitRow(
          l10n.mlAllWithCount(l10n.mlSeriesCount(seriesNames.length)),
          ["${stats.series.fold(0, (sum, s) => sum + s.books)}"],
          series.isEmpty,
          onAllSeries,
          menu("series", "", series.isEmpty, onAllSeries),
        ),
        for (final item in listedSeries)
          SplitRow(
            show(item.name),
            ["${item.books}"],
            series.contains(item.name),
            () => onSeries(item.name, seriesNames),
            menu(
              "series",
              item.name,
              series.contains(item.name),
              () => onSeries(item.name, seriesNames),
            ),
            seriesCover?.call(item.name),
          ),
      ],
    ),
    PanelSpec(
      id: "books",
      keys: [null, ...bookNames],
      heading: l10n.mlColumnBook,
      counts: [l10n.mlColumnYear, l10n.mlColumnParts],
      sort: bookSort,
      onSort: (column) => onSort("books", column),
      rows: [
        SplitRow(
          l10n.mlAllWithCount(l10n.mlBookCount(bookNames.length)),
          ["", "${stats.books.fold(0, (sum, b) => sum + b.parts)}"],
          books.isEmpty,
          onAllBooks,
          menu("books", "", books.isEmpty, onAllBooks),
        ),
        for (final book in listedBooks)
          SplitRow(
            show(book.name),
            ["${book.year ?? ""}", "${book.parts}"],
            books.contains(book.name),
            () => onBook(book.name, bookNames),
            menu(
              "books",
              book.name,
              books.contains(book.name),
              () => onBook(book.name, bookNames),
            ),
            bookCover?.call(book.name),
          ),
      ],
    ),
  ];
}

/// One row of a split panel: a name and counts at its right.
class SplitRow {
  const SplitRow(
    this.name,
    this.counts,
    this.selected,
    this.onTap, [
    this.onMenu,
    this.leading,
  ]);

  final String name;

  /// A picture before the name, such as a cover.
  final Widget? leading;
  final List<String> counts;
  final bool selected;
  final VoidCallback onTap;

  /// Right-click: the menu for everything the row stands for.
  final VoidCallback? onMenu;
}

/// How wide each count column of a split panel is.
const double countWidth = 52;

/// What the rows of each split panel pick.
const Map<String, PickKind> _kinds = {
  "artists": PickKind.artists,
  "albums": PickKind.albums,
  "authors": PickKind.artists,
  "series": PickKind.series,
  "books": PickKind.albums,
  "categories": PickKind.categories,
  "lists": PickKind.lists,
};

/// What a panel of the split layout shows: its list, or its grid of covers
/// (which has the focus and the keys of its own).
class SplitPanelBody extends StatelessWidget {
  const SplitPanelBody({
    super.key,
    required this.skin,
    required this.colors,
    required this.panel,
    required this.focus,
    required this.onFocus,
    required this.keyOf,
    required this.scrollOf,
    this.rowHeight,
  });

  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final PanelSpec panel;
  final String focus;
  final ValueChanged<String> onFocus;
  final Key Function(String panel) keyOf;
  final ScrollController Function(String panel) scrollOf;
  final double? rowHeight;

  @override
  Widget build(BuildContext context) {
    final body =
        panel.grid ??
        PaneFocus(
          key: keyOf(panel.id),
          id: panel.id,
          focus: focus,
          onFocus: onFocus,
          colors: colors,
          child: SplitPane(
            skin: skin,
            colors: colors,
            panel: panel,
            controller: scrollOf(panel.id),
            rowHeight: rowHeight,
          ),
        );
    return switch (panel.space) {
      final space? => PanelSpace(
        panel: space.key,
        onMenu: space.onMenu,
        touch: Touch.of(context),
        child: body,
      ),
      null => body,
    };
  }
}

/// A panel of the split layout: a heading row (a click on a heading sorts by
/// it) and the rows under it, in a list with the skin's scrollbar.
class SplitPane extends StatelessWidget {
  const SplitPane({
    super.key,
    required this.skin,
    required this.colors,
    required this.panel,
    required this.controller,
    this.rowHeight,
  });

  /// How tall a row is by touch, if not as the library's rows are.
  final double? rowHeight;

  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final PanelSpec panel;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    TextStyle style(Color color, {bool bold = false}) => TextStyle(
      color: color,
      fontSize: 11,
      fontWeight: bold ? FontWeight.bold : null,
    );
    final touch = Touch.of(context);
    final needed = SplitPanels.leastWidthOf(panel, touch: touch);
    final shown = SplitPanels.countsShown(panel, touch: touch);
    final headerHeight = headerHeightOf(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: headerHeight,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: colors.normal.withAlpha(90)),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: cellGap),
              child: Row(
                crossAxisAlignment: Touch.of(context)
                    ? CrossAxisAlignment.stretch
                    : CrossAxisAlignment.center,
                children: [
                  _PanelHeading(
                    panel: panel,
                    colors: colors,
                    column: 0,
                    label: panel.heading,
                  ),
                  for (final (i, count) in panel.counts.take(shown).indexed)
                    _PanelHeading(
                      panel: panel,
                      colors: colors,
                      column: i + 1,
                      label: count,
                      width: countWidth,
                    ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: SkinList(
            skin: skin,
            colors: colors,
            controller: controller,
            itemCount: panel.rows.length,
            itemHeight: rowHeight,
            picks: [
              for (final key in panel.keys)
                if ((key, _kinds[panel.id]) case (final name?, final kind?))
                  (kind: kind, name: name)
                else
                  null,
            ],
            itemBuilder: (context, i) {
              final row = panel.rows[i];
              final color = row.selected ? colors.current : colors.normal;
              return Tap(
                behavior: HitTestBehavior.opaque,
                onTap: row.onTap,
                onSecondaryTap: row.onMenu,
                child: ColoredBox(
                  color: row.selected ? colors.selectedBg : colors.normalBg,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: cellGap),
                    child: Row(
                      children: [
                        if (row.leading case final leading?)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: leading,
                          ),
                        Expanded(
                          child: Text(
                            row.name,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: style(color, bold: i == 0),
                          ),
                        ),
                        for (final count in row.counts.take(shown))
                          SizedBox(
                            width: countWidth,
                            child: Text(
                              count,
                              textAlign: TextAlign.right,
                              maxLines: 1,
                              softWrap: false,
                              style: style(color),
                            ),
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
    // A panel squeezed under what its counts need is clipped, not laid out
    // overflowing.
    return LayoutBuilder(
      builder: (context, box) {
        // Squeezed under its header's height too (a pane dragged shut).
        final width = max(box.maxWidth, needed);
        final height = max(box.maxHeight, headerHeight + 1);
        if (width == box.maxWidth && height == box.maxHeight) return content;
        return ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: width,
            maxWidth: width,
            minHeight: height,
            maxHeight: height,
            child: content,
          ),
        );
      },
    );
  }
}

/// The bar between the panels and the tracks of the split layout: dragged
/// up or down (the same as [PaneDivider] is sideways).
class HorizontalDivider extends StatelessWidget {
  const HorizontalDivider({
    super.key,
    required this.color,
    required this.onDrag,
  });

  final Color color;

  /// Called with how far the pointer moved up or down.
  final ValueChanged<double> onDrag;

  @override
  Widget build(BuildContext context) {
    final bar = SizedBox(
      height: dividerWidthOf(context),
      child: Center(
        child: SizedBox(
          height: dividerLine,
          child: ColoredBox(color: color.withAlpha(215)),
        ),
      ),
    );
    if (Touch.of(context)) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (details) => onDrag(details.delta.dy),
        child: bar,
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.resizeRow,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerMove: (event) => onDrag(event.delta.dy),
        child: bar,
      ),
    );
  }
}

/// The heading of a column of a panel: tap it to sort by it.
class _PanelHeading extends StatelessWidget {
  const _PanelHeading({
    required this.panel,
    required this.colors,
    required this.column,
    required this.label,
    this.width,
  });

  final PanelSpec panel;
  final PlEditConfig colors;
  final int column;
  final String label;
  final double? width;

  @override
  Widget build(BuildContext context) {
    TextStyle style(Color color, {bool bold = false}) => TextStyle(
      color: color,
      fontSize: 11,
      fontWeight: bold ? FontWeight.bold : null,
    );
    final sorted = panel.sort.column == column;
    final name = Text(
      label,
      textAlign: column == 0 ? TextAlign.start : TextAlign.right,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style(colors.normal),
    );
    final text = !sorted
        ? name
        : Row(
            mainAxisAlignment: column == 0
                ? MainAxisAlignment.start
                : MainAxisAlignment.end,
            children: [
              Flexible(child: name),
              const SizedBox(width: 2),
              SortArrow(panel.sort.ascending, colors.normal),
            ],
          );
    final tappable = Tap(
      key: !sorted
          ? null
          : ValueKey(
              "sorted:$label:${panel.sort.ascending ? "up" : "down"}",
            ),
      behavior: HitTestBehavior.opaque,
      onTap: () => panel.onSort(column),
      child: Touch.of(context)
          ? Align(
              alignment: column == 0
                  ? Alignment.centerLeft
                  : Alignment.centerRight,
              child: text,
            )
          : text,
    );
    return width == null
        ? Expanded(child: tappable)
        : SizedBox(width: width, child: tappable);
  }
}
