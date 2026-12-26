import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "../classes/library_view_settings.dart";
import "../generated/library_browser_localizations.dart";
import "../widgets/cover_grid.dart";
import "../widgets/select_area.dart";

import "library_view_columns.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_layouts.dart";
import "library_view_music_body.dart";
import "library_view_podcast.dart";
import "library_view_podcast_search.dart";
import "library_view_split.dart";
import "library_view_toolbar.dart";
import "library_view_touch.dart";
import "library_view_tracks.dart";

/// What the podcast and audiobook view works out from the library and what the
/// user picked, before it draws anything.
class PodcastRows {
  const PodcastRows({
    required this.books,
    required this.everything,
    required this.titles,
    required this.severalBooks,
    required this.tracks,
    required this.bookPanels,
    required this.paths,
    required this.target,
    required this.inBooks,
  });

  /// Works out what the view shows, and keeps the picks to what is there.
  factory PodcastRows.of(
    LayoutHost host,
    LibrarySource? source,
    MediaLibrary browsed,
  ) {
    final view = host.view;
    final books = source?.audiobooks ?? false;
    final completion = source?.completion ?? const PodcastCompletion();
    final everything = [
      for (final t in browsed.search(
        query: host.query.text,
      ))
        if (!host.viewSettings.hideListened ||
            !completion.isCompletedAt(
              t.progress ?? 0,
              t.duration,
            ))
          t,
    ];
    // Audiobooks are also narrowed by author and
    // series.
    bool inBooks(TrackTags track) =>
        !books ||
        ((host.picks.artists.isEmpty ||
                host.picks.artists.contains(track.artist)) &&
            (host.picks.series.isEmpty ||
                host.picks.series.contains(track.series)));
    final titles = books
        ? {
            for (final track in everything)
              if (inBooks(track) && track.album != null) track.album!,
          }.toList()
        : browsed.albums();
    final known = titles.toSet();
    if (!known.containsAll(host.picks.albums)) {
      host.picks.albums = host.picks.albums.intersection(known);
      host.picks.selected = {};
    }
    final listed = [
      for (final track in everything)
        if (inBooks(track) &&
            (host.picks.albums.isEmpty ||
                host.picks.albums.contains(track.album)))
          track,
    ];
    // Several books: the Book column first and the
    // parts grouped by it, unless sorted otherwise.
    final articles = sortArticlesOf(
      view.localizations,
      ignore: view.settings.ignoreArticles,
    );
    final severalBooks = titles.length > 1 && host.picks.albums.length != 1;
    final bookSort = host.viewSettings.bookSortColumn;
    final tracks = !books
        ? LibraryColumn.sorted(
            listed,
            host.viewSettings.sortColumn,
            host.viewSettings.sortAscending,
            ratingOf: host.ratingOf,
            articles: articles,
          )
        : bookSort == null
        ? LibraryColumn.sortedByBook(listed, articles: articles)
        : LibraryColumn.sorted(
            listed,
            bookSort,
            host.viewSettings.bookSortAscending,
            ratingOf: host.ratingOf,
            articles: articles,
          );
    List<PanelSpec>? bookPanels;
    if (books && host.viewSettings.bookLayout == MusicLayout.split) {
      final display = nameDisplay(
        articles,
        atEnd: view.settings.articlesAtEnd,
      );
      // How each panel shows what it lists: covers before the rows, or a
      // grid of them in place of the rows.
      final authorLook = view.settings.lookOf(PanelKeys.bookAuthors);
      final seriesLook = view.settings.lookOf(PanelKeys.bookSeries);
      final bookLook = view.settings.lookOf(PanelKeys.books);
      // The tracks of each author, series and book the panels list, as
      // BookStats counts them: the series of the authors picked, the books
      // of the authors and series picked.
      Map<String, List<TrackTags>> grouped(
        String? Function(TrackTags track) nameOf,
        bool Function(TrackTags track) listed,
      ) {
        final groups = <String, List<TrackTags>>{};
        for (final track in everything) {
          final name = nameOf(track);
          if (name == null || !listed(track)) continue;
          (groups[name] ??= []).add(track);
        }
        return groups;
      }

      const none = <String, List<TrackTags>>{};
      final byPickedAuthor = host.picks.artists;
      final pickedSeries = host.picks.series;
      bool inPicks(TrackTags track) =>
          (byPickedAuthor.isEmpty || byPickedAuthor.contains(track.artist)) &&
          (pickedSeries.isEmpty || pickedSeries.contains(track.series));
      final authorGroups = authorLook == PanelLook.list
          ? none
          : grouped((t) => t.artist, (_) => true);
      final seriesGroups = seriesLook == PanelLook.list
          ? none
          : grouped((t) => t.series, (t) => inPicks(t) && t.album != null);
      final bookGroups = bookLook == PanelLook.list
          ? none
          : grouped((t) => t.album, (t) => inPicks(t) && t.album != null);
      // The picture a row's cover shows: the one most of its tracks have,
      // loaded from its address, or none where it has no picture.
      String? pictureOf(List<TrackTags> group) {
        final counts = <String, int>{};
        for (final track in group) {
          if (track.imageUrl case final url?) {
            counts[url] = (counts[url] ?? 0) + 1;
          }
        }
        if (counts.isEmpty) return null;
        return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
      }

      Future<ImageProvider?> Function()? loaderOf(String? url) =>
          url == null ? null : () async => view.coverProvider(url);
      bookPanels = bookPanelSpecs(
        view.localizations,
        articles: articles,
        display: display,
        BookStats.of(everything, host.picks.artists, host.picks.series),
        onMenu: (panel, name) => host.panelMenu(panel, name, everything),
        sorts: host.viewSettings.panelSorts,
        onSort: host.viewSettings.sortPanel,
        authors: host.picks.artists,
        series: host.picks.series,
        books: host.picks.albums,
        onAll: host.picks.pickAll,
        onAuthor: host.picks.pickArtist,
        onAllSeries: host.picks.pickNoSeries,
        onSeries: host.picks.pickSeries,
        onAllBooks: host.picks.pickNoAlbums,
        onBook: host.picks.pickAlbumOnly,
        authorCover: authorLook == PanelLook.list
            ? null
            : (name) => PaneCover(
                key: ValueKey("pane-cover:author:$name"),
                colors: host.colors,
                icon: Icons.person_outline,
                load: loaderOf(pictureOf(authorGroups[name] ?? const [])),
              ),
        seriesCover: seriesLook == PanelLook.list
            ? null
            : (name) => PaneCover(
                key: ValueKey("pane-cover:series:$name"),
                colors: host.colors,
                icon: Icons.collections_bookmark_outlined,
                load: loaderOf(pictureOf(seriesGroups[name] ?? const [])),
              ),
        bookCover: bookLook == PanelLook.list
            ? null
            : (name) => PaneCover(
                key: ValueKey("pane-cover:book:$name"),
                colors: host.colors,
                icon: Icons.menu_book,
                load: loaderOf(pictureOf(bookGroups[name] ?? const [])),
              ),
      );
      // A panel the settings show as covers gets a grid of them in place
      // of its rows, the tiles in the order the tracks list them.
      if (authorLook == PanelLook.covers ||
          seriesLook == PanelLook.covers ||
          bookLook == PanelLook.covers) {
        final l10n = lookupLibraryBrowserLocalizations(
          Locale(view.localizations.localeName.split("_").first),
        );
        final size = host.coverSize("books", CoverGrid.defaultTileWidth);
        List<CoverItem> tiles(
          String kind,
          Map<String, List<TrackTags>> groups,
          String Function(List<TrackTags> group) subtitleOf,
          bool Function(String name) pickedOf,
          void Function(String name, List<String> names) pick,
        ) => [
          for (final entry in groups.entries)
            () {
              final group = entry.value;
              final name = entry.key;
              final first = group.first;
              final groupPaths = [for (final t in group) t.path];
              final picked = pickedOf(name);
              void tap() => pick(name, [for (final g in groups.entries) g.key]);
              return CoverItem(
                key: "$kind:$name",
                title: display(name),
                subtitle: subtitleOf(group),
                coverPath: first.path,
                imageUrl: pictureOf(group),
                pick: (
                  kind: switch (kind) {
                    "author" => PickKind.artists,
                    "series" => PickKind.series,
                    _ => PickKind.albums,
                  },
                  name: name,
                ),
                picked: picked,
                onTap: tap,
                onPlay: () => view.onPlay(groupPaths),
                onMenu: () {
                  if (!picked) tap();
                  view.onContextMenu(groupPaths);
                },
              );
            }(),
        ];
        bookPanels = [
          for (final panel in bookPanels)
            switch (panel.id) {
              "authors" when authorLook == PanelLook.covers => panel.withGrid(
                host.coverGrid(
                  tiles(
                    "author",
                    authorGroups,
                    (group) => l10n.mlBookCount(
                      {for (final t in group) t.album}.length,
                    ),
                    (name) => host.picks.artists.contains(name),
                    host.picks.pickArtist,
                  ),
                  host.colors,
                  id: "authors",
                  tileWidth: size,
                ),
              ),
              "series" when seriesLook == PanelLook.covers => panel.withGrid(
                host.coverGrid(
                  tiles(
                    "series",
                    seriesGroups,
                    (group) => l10n.mlBookCount(
                      {for (final t in group) t.album}.length,
                    ),
                    (name) => host.picks.series.contains(name),
                    host.picks.pickSeries,
                  ),
                  host.colors,
                  id: "series",
                  tileWidth: size,
                ),
              ),
              "books" when bookLook == PanelLook.covers => panel.withGrid(
                host.coverGrid(
                  tiles(
                    "book",
                    bookGroups,
                    (group) => group.first.artist ?? "",
                    (name) => host.picks.albums.contains(name),
                    host.picks.pickAlbumOnly,
                  ),
                  host.colors,
                  id: "books",
                  tileWidth: size,
                ),
              ),
              _ => panel,
            },
        ];
      }
    }
    bookPanels = bookPanels == null
        ? null
        : [
            for (final panel in bookPanels)
              switch (host.panelKey(panel.id)) {
                final key? => panel.withSpace((
                  key: key,
                  onMenu: host.spaceMenu(key),
                )),
                null => panel,
              },
          ];
    // The panels the arrow keys move between, and
    // what each lists.
    host.panels.names = bookPanels != null
        ? const [
            "authors",
            "series",
            "books",
            "tracks",
          ]
        : titles.length > 1
        ? const ["list", "tracks"]
        : const ["tracks"];
    host.panels.rows = {
      for (final panel in bookPanels ?? const <PanelSpec>[])
        panel.id: [
          for (final row in panel.rows)
            (selected: row.selected, pick: row.onTap),
        ],
    };
    if (!host.panels.names.contains(host.panels.focus)) {
      host.panels.focus = "tracks";
    }
    final paths = [for (final t in tracks) t.path];
    host.navPaths = paths;
    final shown = paths.toSet();
    if (!shown.containsAll(host.picks.selected)) {
      host.picks.selected = host.picks.selected.intersection(shown);
    }
    final target = host.picks.selected.isEmpty
        ? paths
        : [
            for (final path in paths)
              if (host.picks.selected.contains(path)) path,
          ];
    return PodcastRows(
      books: books,
      everything: everything,
      titles: titles,
      severalBooks: severalBooks,
      tracks: tracks,
      bookPanels: bookPanels,
      paths: paths,
      target: target,
      inBooks: inBooks,
    );
  }

  final bool books;
  final List<TrackTags> everything;
  final List<String> titles;
  final bool severalBooks;
  final List<TrackTags> tracks;
  final List<PanelSpec>? bookPanels;
  final List<String> paths;
  final List<String> target;
  final bool Function(TrackTags track) inBooks;

  /// Whether anything in the view, laid out as [layout], is a grid of covers,
  /// whose size the user can choose.
  bool showsCovers(MusicLayout layout, LibraryViewSettings settings) {
    if (everything.isEmpty) return false;
    if (layout == MusicLayout.covers) return true;
    if (bookPanels case final panels?) {
      return panels.any((panel) => panel.grid != null);
    }
    // The list beside the episodes, there when there is more than one to
    // pick from.
    return layout == MusicLayout.browser &&
        titles.length > 1 &&
        settings.lookOf(books ? PanelKeys.books : PanelKeys.podcasts) ==
            PanelLook.covers;
  }
}

/// What the Media Library shows for a podcast or audiobook source.
class PodcastBody extends StatelessWidget {
  const PodcastBody({
    super.key,
    required this.host,
    required this.source,
    required this.browsed,
    required this.outer,
  });

  final LayoutHost host;
  final LibrarySource? source;
  final MediaLibrary browsed;

  /// The room the whole window has.
  final BoxConstraints outer;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final view = host.view;
    final colors = view.colors;
    return ListenableBuilder(
      listenable: browsed,
      builder: (context, _) {
        final rows = PodcastRows.of(host, source, browsed);
        final books = rows.books;
        final everything = rows.everything;
        final titles = rows.titles;
        final severalBooks = rows.severalBooks;
        final tracks = rows.tracks;
        final bookPanels = rows.bookPanels;
        final paths = rows.paths;
        final target = rows.target;
        final inBooks = rows.inBooks;
        // How the list of podcasts or books beside the episodes shows
        // what it lists: covers before the rows, or a grid in place of
        // the list.
        final listLook = view.settings.lookOf(
          books ? PanelKeys.books : PanelKeys.podcasts,
        );
        final listSize = host.coverSize(
          books ? "books" : "podcasts",
          CoverGrid.defaultTileWidth,
        );
        final listKey = books ? PanelKeys.books : PanelKeys.podcasts;
        final episodesKey = books
            ? PanelKeys.bookParts
            : PanelKeys.podcastEpisodes;
        final listHidden = view.settings.hiddenArtwork.contains(listKey);
        final coversLayout =
            (books
                ? host.viewSettings.bookLayout
                : host.viewSettings.podcastLayout) ==
            MusicLayout.covers;
        return Column(
          children: [
            SearchRow(
              controller: host.query,
              focusNode: host.queryFocus,
              colors: colors,
              label: l10n.mlSearch,
              clearLabel: l10n.mlTouchClearSearch,
              short: outer.maxHeight < touchShortBelow,
              compact: view.sourcesOnTop,
              localizations: view.localizations,
              sortChoices: view.onShowChoices == null
                  ? const []
                  : host.sortChoices(
                      books
                          ? host.viewSettings.bookColumns
                          : host.viewSettings.columns,
                      books
                          ? host.viewSettings.bookSortColumn
                          : host.viewSettings.sortColumn,
                      books
                          ? host.viewSettings.bookSortAscending
                          : host.viewSettings.sortAscending,
                      books
                          ? host.viewSettings.sortBooksBy
                          : host.viewSettings.sortBy,
                      audiobooks: books,
                      arrow: false,
                    ),
              sortAscending: books
                  ? host.viewSettings.bookSortAscending
                  : host.viewSettings.sortAscending,
              onFlipSort: () => host.update(() {
                if (books) {
                  host.viewSettings.bookSortAscending =
                      !host.viewSettings.bookSortAscending;
                } else {
                  host.viewSettings.sortAscending =
                      !host.viewSettings.sortAscending;
                }
                host.viewSettings.remember();
              }),
              toggles: [
                ViewToggle(
                  label: l10n.mlHideListened,
                  value: host.viewSettings.hideListened,
                  onChanged: (hide) => host.update(() {
                    host.viewSettings.hideListened = hide;
                    host.picks.selected = {};
                    host.viewSettings.remember();
                  }),
                ),
              ],
              tools: host.tools(
                host.sortButton(
                  books
                      ? host.viewSettings.bookColumns
                      : host.viewSettings.columns,
                  books
                      ? host.viewSettings.bookSortColumn
                      : host.viewSettings.sortColumn,
                  books
                      ? host.viewSettings.bookSortAscending
                      : host.viewSettings.sortAscending,
                  books
                      ? host.viewSettings.sortBooksBy
                      : host.viewSettings.sortBy,
                  audiobooks: books,
                ),
              ),
              trailing: VideoControls(
                colors: colors,
                sort: host.viewSettings.videoSort,
                filter: host.viewSettings.videoFilter,
                shows: false,
                onSort: (_) {},
                onFilter: (_) {},
                onlyHide: true,
                hide: host.viewSettings.hideListened,
                hideLabel: l10n.mlHideListened,
                hideTip: l10n.mlHideListenedTip,
                onHide: (hide) => host.update(() {
                  host.viewSettings.hideListened = hide;
                  host.picks.selected = {};
                  host.viewSettings.remember();
                }),
              ),
              leading: LayoutButtons(
                colors: colors,
                localizations: view.localizations,
                layout: books
                    ? host.viewSettings.bookLayout
                    : host.viewSettings.podcastLayout,
                layouts: books
                    ? const [
                        MusicLayout.tracks,
                        MusicLayout.browser,
                        MusicLayout.split,
                        MusicLayout.covers,
                      ]
                    : const [
                        MusicLayout.tracks,
                        MusicLayout.browser,
                        MusicLayout.covers,
                      ],
                kind: books ? LayoutKind.books : LayoutKind.podcasts,
                coverSize: host.coverSize(
                  books ? "books" : "podcasts",
                  CoverGrid.defaultTileWidth,
                ),
                onCoverSize:
                    rows.showsCovers(
                      books
                          ? host.viewSettings.bookLayout
                          : host.viewSettings.podcastLayout,
                      view.settings,
                    )
                    ? (size) => host.viewSettings.setCoverSize(
                        books ? "books" : "podcasts",
                        size,
                      )
                    : null,
                onLayout: host.setBookLayout,
              ),
            ),
            Expanded(
              child: PodcastSearchResults(
                query: host.query,
                colors: colors,
                coverProvider: view.coverProvider,
                child: PodcastBrowser(
                  panels: bookPanels,
                  // Hidden, the covers give way to the list of names.
                  cover: coversLayout && !listHidden
                      ? host.coverGrid(
                          host.coverItems(
                            [
                              for (final t in everything)
                                if (inBooks(t)) t,
                            ],
                            paths,
                            books: books,
                            podcasts: true,
                            movies: false,
                            shows: false,
                          ),
                          colors,
                          tileWidth: host.coverSize(
                            books ? "books" : "podcasts",
                            CoverGrid.defaultTileWidth,
                          ),
                        )
                      : null,
                  focus: host.panels.focus,
                  onFocus: host.panels.focusOn,
                  scrollOf: host.panels.scrollOf,
                  keyOf: host.panels.keyOf,
                  onListRows: (rows) => host.panels.rows["list"] = [
                    for (final row in rows)
                      (
                        selected: row.selected,
                        pick: row.onTap,
                      ),
                  ],
                  onGroupMenu: (podcast) => host.artworkMenu(listKey, [
                    for (final t in everything)
                      if (inBooks(t) && (podcast == null || t.album == podcast))
                        t.path,
                  ]),
                  listKey: listKey,
                  listHidden: listHidden,
                  onListSpaceMenu: host.spaceMenu(
                    listKey,
                    grid: coversLayout,
                  ),
                  episodesKey: episodesKey,
                  onEpisodesSpaceMenu: host.spaceMenu(episodesKey),
                  touch: view.touch,
                  splitFraction: host.viewSettings.splitFraction,
                  onSplitMoved: host.viewSettings.moveSplit,
                  splitWeights: host.viewSettings.splitShares["books"],
                  onSplitWeights: (divider, moved, width, leasts) =>
                      host.viewSettings.resizePanels(
                        "books",
                        3,
                        divider,
                        moved,
                        width,
                        leasts,
                      ),
                  skin: view.skin,
                  colors: colors,
                  localizations: view.localizations,
                  audiobooks: source?.audiobooks ?? false,
                  episodesOnly:
                      (books
                          ? host.viewSettings.bookLayout
                          : host.viewSettings.podcastLayout) ==
                      MusicLayout.tracks,
                  rowArtwork: books
                      ? host.view.settings.bookArtwork
                      : host.view.settings.podcastArtwork,
                  listCovers: listLook != PanelLook.list,
                  listGrid: listLook == PanelLook.covers
                      ? host.coverGrid(
                          host.coverItems(
                            [
                              for (final t in everything)
                                if (inBooks(t)) t,
                            ],
                            paths,
                            books: books,
                            podcasts: true,
                            movies: false,
                            shows: false,
                          ),
                          colors,
                          id: "list",
                          tileWidth: listSize,
                        )
                      : null,
                  listTileWidth: listSize,
                  podcasts: titles,
                  counts: episodeCountsOf(
                    browsed.tracks,
                    source?.completion ?? const PodcastCompletion(),
                  ),
                  picked: host.picks.albums,
                  onAll: host.picks.pickAll,
                  onPodcast: (title) =>
                      host.picks.pickAlbum(null, title, titles),
                  tracks: tracks,
                  allTracks: browsed.tracks,
                  selected: host.picks.selected,
                  onSelect: (path) => host.picks.selectTrack(path, paths),
                  onPlay: (path) => view.onPlay([path]),
                  onContextMenu: (path) => host.trackMenu(path, paths),
                  sortColumn: !books
                      ? host.viewSettings.sortColumn
                      : host.viewSettings.bookSortColumn ??
                            (severalBooks ? LibraryColumn.album : null),
                  sortAscending: books
                      ? host.viewSettings.bookSortAscending
                      : host.viewSettings.sortAscending,
                  onSort: books
                      ? host.viewSettings.sortBooksBy
                      : host.viewSettings.sortBy,
                  columns: books
                      ? host.viewSettings.bookColumns
                      : host.viewSettings.columns,
                  onMoveColumn: (moved, target) => host.viewSettings.moveColumn(
                    moved,
                    target,
                    books: books,
                  ),
                  widths: host.widths,
                  onResizeColumn: host.viewSettings.resizeColumn,
                  onResetColumn: host.viewSettings.resetColumn,
                  coverCollapsed: host.viewSettings.coverCollapsed,
                  onToggleCover: host.viewSettings.toggleCover,
                  detailsExtra: host.viewSettings.detailsExtra,
                  onGrowDetails: host.viewSettings.growDetails,
                  tableKey: host.podcastTable,
                  detailsRequest: host.detailsRequest,
                  onDetailsOpened: host.detailsOpened,
                  onOpenArtwork: view.onOpenArtwork,
                  onPlayAt: view.onPlayAt,
                  coverProvider: view.coverProvider,
                  scanning: browsed.scanning,
                  empty: browsed.isEmpty,
                  emptyText: host.emptyText(source),
                ),
              ),
            ),
            StatusRow(
              localizations: view.localizations,
              buttonBuilder: view.buttonBuilder,
              colors: colors,
              status: browsed.scanning
                  ? ScanningText(count: browsed.scanned)
                  : Text(
                      host.picks.selected.isEmpty
                          ? view.localizations.mlTrackCount(
                              tracks.length,
                            )
                          : view.localizations.mlSelectedTrackCount(
                              host.picks.selected.length,
                            ),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
              playLabel: view.localizations.play,
              addLabel: l10n.mlAddMediaButton,
              onAdd: view.onAddMedia,
              enqueueLabel: l10n.mlEnqueue,
              enabled: target.isNotEmpty,
              selected: host.picks.selected.length,
              onPlay: () => view.onPlay(target),
              onEnqueue: () => view.onEnqueue(target),
            ),
          ],
        );
      },
    );
  }
}
