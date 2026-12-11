part of "library_view.dart";

/// What the Media Library shows for a podcast or audiobook source.
extension on _LibraryViewState {
  Widget _podcastBody(
    BuildContext context, {
    required LibrarySource? source,
    required MediaLibrary browsed,
    required BoxConstraints outer,
    required Widget Function(Widget content) frame,
  }) {
    final colors = widget.colors;
    return frame(
      ListenableBuilder(
        listenable: browsed,
        builder: (context, _) {
          final books = source?.audiobooks ?? false;
          final completion = source?.completion ?? const PodcastCompletion();
          final everything = [
            for (final t in browsed.search(
              query: _query.text,
            ))
              if (!_viewSettings.hideListened ||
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
              ((_picks.artists.isEmpty ||
                      _picks.artists.contains(track.artist)) &&
                  (_picks.series.isEmpty ||
                      _picks.series.contains(track.series)));
          final titles = books
              ? {
                  for (final track in everything)
                    if (inBooks(track) && track.album != null) track.album!,
                }.toList()
              : browsed.albums();
          final known = titles.toSet();
          if (!known.containsAll(_picks.albums)) {
            _picks.albums = _picks.albums.intersection(known);
            _picks.selected = {};
          }
          final listed = [
            for (final track in everything)
              if (inBooks(track) &&
                  (_picks.albums.isEmpty ||
                      _picks.albums.contains(track.album)))
                track,
          ];
          // Several books: the Book column first and the
          // parts grouped by it, unless sorted otherwise.
          final severalBooks = titles.length > 1 && _picks.albums.length != 1;
          final bookSort = _viewSettings.bookSortColumn;
          final tracks = !books
              ? LibraryColumn.sorted(
                  listed,
                  _viewSettings.sortColumn,
                  _viewSettings.sortAscending,
                  ratingOf: _ratingOf,
                )
              : bookSort == null
              ? LibraryColumn.sortedByBook(listed)
              : LibraryColumn.sorted(
                  listed,
                  bookSort,
                  _viewSettings.bookSortAscending,
                  ratingOf: _ratingOf,
                );
          final bookPanels =
              books && _viewSettings.bookLayout == MusicLayout.split
              ? _bookPanels(
                  widget.localizations,
                  _BookStats.of(
                    everything,
                    _picks.artists,
                    _picks.series,
                  ),
                  onMenu: (panel, name) => _panelMenu(panel, name, everything),
                  sorts: _viewSettings.panelSorts,
                  onSort: _sortPanel,
                  authors: _picks.artists,
                  series: _picks.series,
                  books: _picks.albums,
                  onAll: _picks.pickAll,
                  onAuthor: _picks.pickArtist,
                  onAllSeries: _picks.pickNoSeries,
                  onSeries: _picks.pickSeries,
                  onAllBooks: _picks.pickNoAlbums,
                  onBook: _picks.pickAlbumOnly,
                )
              : null;
          // The panels the arrow keys move between, and
          // what each lists.
          _panels.names = bookPanels != null
              ? const [
                  "authors",
                  "series",
                  "books",
                  "tracks",
                ]
              : titles.length > 1
              ? const ["list", "tracks"]
              : const ["tracks"];
          _panels.rows = {
            for (final panel in bookPanels ?? const <_PanelSpec>[])
              panel.id: [
                for (final row in panel.rows)
                  (selected: row.selected, pick: row.onTap),
              ],
          };
          if (!_panels.names.contains(_panels.focus)) {
            _panels.focus = "tracks";
          }
          final paths = [for (final t in tracks) t.path];
          _navPaths = paths;
          final shown = paths.toSet();
          if (!shown.containsAll(_picks.selected)) {
            _picks.selected = _picks.selected.intersection(shown);
          }
          final target = _picks.selected.isEmpty
              ? paths
              : [
                  for (final path in paths)
                    if (_picks.selected.contains(path)) path,
                ];
          return Column(
            children: [
              _SearchRow(
                controller: _query,
                focusNode: _queryFocus,
                colors: colors,
                label: widget.localizations.mlSearch,
                clearLabel: widget.localizations.mlTouchClearSearch,
                short: outer.maxHeight < _touchShortBelow,
                compact: widget.sourcesOnTop,
                localizations: widget.localizations,
                sortChoices: widget.onShowChoices == null
                    ? const []
                    : _sortChoices(
                        books
                            ? _viewSettings.bookColumns
                            : _viewSettings.columns,
                        books
                            ? _viewSettings.bookSortColumn
                            : _viewSettings.sortColumn,
                        books
                            ? _viewSettings.bookSortAscending
                            : _viewSettings.sortAscending,
                        books ? _sortBooksBy : _sortBy,
                        audiobooks: books,
                        arrow: false,
                      ),
                sortAscending: books
                    ? _viewSettings.bookSortAscending
                    : _viewSettings.sortAscending,
                onFlipSort: () => _update(() {
                  if (books) {
                    _viewSettings.bookSortAscending =
                        !_viewSettings.bookSortAscending;
                  } else {
                    _viewSettings.sortAscending = !_viewSettings.sortAscending;
                  }
                  _remember();
                }),
                toggles: [
                  _ViewToggle(
                    label: widget.localizations.mlHideListened,
                    value: _viewSettings.hideListened,
                    onChanged: (hide) => _update(() {
                      _viewSettings.hideListened = hide;
                      _picks.selected = {};
                      _remember();
                    }),
                  ),
                ],
                tools: _tools(
                  _sortButton(
                    books ? _viewSettings.bookColumns : _viewSettings.columns,
                    books
                        ? _viewSettings.bookSortColumn
                        : _viewSettings.sortColumn,
                    books
                        ? _viewSettings.bookSortAscending
                        : _viewSettings.sortAscending,
                    books ? _sortBooksBy : _sortBy,
                    audiobooks: books,
                  ),
                ),
                trailing: _VideoControls(
                  colors: colors,
                  localizations: widget.localizations,
                  sort: _viewSettings.videoSort,
                  filter: _viewSettings.videoFilter,
                  shows: false,
                  onSort: (_) {},
                  onFilter: (_) {},
                  onlyHide: true,
                  hide: _viewSettings.hideListened,
                  hideLabel: widget.localizations.mlHideListened,
                  hideTip: widget.localizations.mlHideListenedTip,
                  onHide: (hide) => _update(() {
                    _viewSettings.hideListened = hide;
                    _picks.selected = {};
                    _remember();
                  }),
                ),
                leading: _LayoutButtons(
                  colors: colors,
                  localizations: widget.localizations,
                  layout: books
                      ? _viewSettings.bookLayout
                      : _viewSettings.podcastLayout,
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
                  kind: books ? _LayoutKind.books : _LayoutKind.podcasts,
                  coverSize: _coverSize(
                    books ? "books" : "podcasts",
                    CoverGrid.defaultTileWidth,
                  ),
                  onCoverSize: (size) => _setCoverSize(
                    books ? "books" : "podcasts",
                    size,
                  ),
                  onLayout: _setBookLayout,
                ),
              ),
              Expanded(
                child: _PodcastBrowser(
                  panels: bookPanels,
                  cover:
                      (books
                              ? _viewSettings.bookLayout
                              : _viewSettings.podcastLayout) ==
                          MusicLayout.covers
                      ? _coverGrid(
                          _coverItems(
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
                          tileWidth: _coverSize(
                            books ? "books" : "podcasts",
                            CoverGrid.defaultTileWidth,
                          ),
                        )
                      : null,
                  focus: _panels.focus,
                  onFocus: _panels.focusOn,
                  scrollOf: _panels.scrollOf,
                  keyOf: _panels.keyOf,
                  onListRows: (rows) => _panels.rows["list"] = [
                    for (final row in rows)
                      (
                        selected: row.selected,
                        pick: row.onTap,
                      ),
                  ],
                  onGroupMenu: (podcast) => widget.onContextMenu([
                    for (final t in everything)
                      if (inBooks(t) && (podcast == null || t.album == podcast))
                        t.path,
                  ]),
                  splitFraction: _viewSettings.splitFraction,
                  onSplitMoved: _moveSplit,
                  splitWeights: _viewSettings.splitShares["books"],
                  onSplitWeights: (divider, moved, width, leasts) =>
                      _resizePanels(
                        "books",
                        3,
                        divider,
                        moved,
                        width,
                        leasts,
                      ),
                  skin: widget.skin,
                  colors: colors,
                  localizations: widget.localizations,
                  audiobooks: source?.audiobooks ?? false,
                  episodesOnly:
                      (books
                          ? _viewSettings.bookLayout
                          : _viewSettings.podcastLayout) ==
                      MusicLayout.tracks,
                  podcasts: titles,
                  counts: _episodeCounts(
                    browsed.tracks,
                    source?.completion ?? const PodcastCompletion(),
                  ),
                  picked: _picks.albums,
                  onAll: _picks.pickAll,
                  onPodcast: (title) => _picks.pickAlbum(null, title, titles),
                  tracks: tracks,
                  selected: _picks.selected,
                  onSelect: (path) => _picks.selectTrack(path, paths),
                  onPlay: (path) => widget.onPlay([path]),
                  onContextMenu: (path) => _trackMenu(path, paths),
                  sortColumn: !books
                      ? _viewSettings.sortColumn
                      : _viewSettings.bookSortColumn ??
                            (severalBooks ? LibraryColumn.album : null),
                  sortAscending: books
                      ? _viewSettings.bookSortAscending
                      : _viewSettings.sortAscending,
                  onSort: books ? _sortBooksBy : _sortBy,
                  columns: books
                      ? _viewSettings.bookColumns
                      : _viewSettings.columns,
                  onMoveColumn: (moved, target) => _moveColumn(
                    moved,
                    target,
                    books: books,
                  ),
                  widths: _widths,
                  onResizeColumn: _resizeColumn,
                  onResetColumn: _resetColumn,
                  coverCollapsed: _viewSettings.coverCollapsed,
                  onToggleCover: _toggleCover,
                  detailsExtra: _viewSettings.detailsExtra,
                  onGrowDetails: _growDetails,
                  tableKey: _podcastTable,
                  onOpenArtwork: widget.onOpenArtwork,
                  onPlayAt: widget.onPlayAt,
                  coverProvider: widget.coverProvider,
                  scanning: browsed.scanning,
                  empty: browsed.isEmpty,
                  emptyText: _emptyText(source),
                ),
              ),
              _StatusRow(
                localizations: widget.localizations,
                buttonBuilder: widget.buttonBuilder,
                colors: colors,
                status: browsed.scanning
                    ? ScanningText(
                        localizations: widget.localizations,
                        count: browsed.scanned,
                      )
                    : Text(
                        _picks.selected.isEmpty
                            ? widget.localizations.mlTrackCount(
                                tracks.length,
                              )
                            : widget.localizations.mlSelectedTrackCount(
                                _picks.selected.length,
                              ),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                playLabel: widget.localizations.play,
                addLabel: widget.localizations.mlAddMediaButton,
                onAdd: widget.onAddMedia,
                enqueueLabel: widget.localizations.mlEnqueue,
                enabled: target.isNotEmpty,
                selected: _picks.selected.length,
                onPlay: () => widget.onPlay(target),
                onEnqueue: () => widget.onEnqueue(target),
              ),
            ],
          );
        },
      ),
    );
  }
}
