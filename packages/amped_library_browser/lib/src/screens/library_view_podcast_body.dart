import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";

import "../widgets/cover_grid.dart";

import "library_view_columns.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_layouts.dart";
import "library_view_podcast.dart";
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
    final bookPanels =
        books && host.viewSettings.bookLayout == MusicLayout.split
        ? bookPanelSpecs(
            view.localizations,
            articles: articles,
            display: nameDisplay(
              articles,
              atEnd: view.settings.articlesAtEnd,
            ),
            BookStats.of(
              everything,
              host.picks.artists,
              host.picks.series,
            ),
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
          )
        : null;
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
        return Column(
          children: [
            SearchRow(
              controller: host.query,
              focusNode: host.queryFocus,
              colors: colors,
              label: view.localizations.mlSearch,
              clearLabel: view.localizations.mlTouchClearSearch,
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
                  label: view.localizations.mlHideListened,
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
                localizations: view.localizations,
                sort: host.viewSettings.videoSort,
                filter: host.viewSettings.videoFilter,
                shows: false,
                onSort: (_) {},
                onFilter: (_) {},
                onlyHide: true,
                hide: host.viewSettings.hideListened,
                hideLabel: view.localizations.mlHideListened,
                hideTip: view.localizations.mlHideListenedTip,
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
                onCoverSize: (size) => host.viewSettings.setCoverSize(
                  books ? "books" : "podcasts",
                  size,
                ),
                onLayout: host.setBookLayout,
              ),
            ),
            Expanded(
              child: PodcastBrowser(
                panels: bookPanels,
                cover:
                    (books
                            ? host.viewSettings.bookLayout
                            : host.viewSettings.podcastLayout) ==
                        MusicLayout.covers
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
                onGroupMenu: (podcast) => view.onContextMenu([
                  for (final t in everything)
                    if (inBooks(t) && (podcast == null || t.album == podcast))
                      t.path,
                ]),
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
                podcasts: titles,
                counts: episodeCountsOf(
                  browsed.tracks,
                  source?.completion ?? const PodcastCompletion(),
                ),
                picked: host.picks.albums,
                onAll: host.picks.pickAll,
                onPodcast: (title) => host.picks.pickAlbum(null, title, titles),
                tracks: tracks,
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
                onOpenArtwork: view.onOpenArtwork,
                onPlayAt: view.onPlayAt,
                coverProvider: view.coverProvider,
                scanning: browsed.scanning,
                empty: browsed.isEmpty,
                emptyText: host.emptyText(source),
              ),
            ),
            StatusRow(
              localizations: view.localizations,
              buttonBuilder: view.buttonBuilder,
              colors: colors,
              status: browsed.scanning
                  ? ScanningText(
                      localizations: view.localizations,
                      count: browsed.scanned,
                    )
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
              addLabel: view.localizations.mlAddMediaButton,
              onAdd: view.onAddMedia,
              enqueueLabel: view.localizations.mlEnqueue,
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
