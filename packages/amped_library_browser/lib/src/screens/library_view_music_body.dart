part of "library_view.dart";

/// What the music, movie and show views work out from the library and what
/// the user picked, before they draw anything.
class _MusicRows {
  const _MusicRows({
    required this.library,
    required this.source,
    required this.layout,
    required this.isMovies,
    required this.video,
    required this.tracks,
    required this.paths,
    required this.target,
    required this.scanStatus,
    required this.dateOf,
    required this.everything,
    required this.dates,
  });

  final MediaLibrary library;
  final LibrarySource? source;
  final MusicLayout layout;
  final bool isMovies;
  final bool video;
  final List<TrackTags> tracks;
  final List<String> paths;
  final List<String> target;
  final Widget scanStatus;
  final DateTime? Function(TrackTags track) dateOf;
  final List<TrackTags> everything;
  final Map<String, DateTime?> dates;
}

/// What the layouts of the music, movie and show panes are made of: the
/// room they have, the tracks pane and the lists the drill-down and the browser
/// show.
class _PaneKit {
  const _PaneKit({
    required this.rows,
    required this.constraints,
    required this.widest,
    required this.browserWidth,
    required this.content,
    required this.splitPanels,
    required this.pagedLabels,
    required this.browserPane,
    required this.drillPane,
    required this.drillArtists,
    required this.drillAlbums,
    required this.drillHasAlbums,
  });

  final _MusicRows rows;
  final BoxConstraints constraints;

  /// The widest the browser pane can be made.
  final double widest;
  final double browserWidth;

  /// The tracks.
  final Widget content;
  final List<_PanelSpec>? splitPanels;

  /// The headings of the panes when they are shown a page at a time, or none.
  final List<String>? Function(String a, String b, String c) pagedLabels;
  final Widget browserPane;

  /// A list pane of the drill-down.
  final Widget Function(String id, List<_BrowserRow> rows) drillPane;
  final List<String> drillArtists;
  final List<String> drillAlbums;
  final bool drillHasAlbums;
}

/// What the Media Library shows for music, movies and shows.
extension on _LibraryViewState {
  Widget _musicBody(
    BuildContext context, {
    required LibrarySource? source,
    required MediaLibrary browsed,
    required BoxConstraints outer,
    required bool compact,
    required Widget Function(Widget content) frame,
  }) {
    return frame(
      ListenableBuilder(
        listenable: browsed,
        builder: (context, _) {
          final rows = _musicRows(source, browsed);
          if (compact) return _compactMusic(rows);
          return Column(
            children: [
              _musicSearchRow(rows, outer),
              _musicPanes(rows),
              _musicStatusRow(rows),
            ],
          );
        },
      ),
    );
  }

  /// Works out what the views show, and keeps the picks to what is there.
  _MusicRows _musicRows(LibrarySource? source, MediaLibrary browsed) {
    final library = browsed;
    // Movies are a plain list; the rest, as chosen.
    final video = source?.shows ?? false;
    // Shows have no albums to drill through: their list.
    final layout = (source?.movies ?? false)
        ? _viewSettings.movieLayout
        : video && _viewSettings.musicLayout == MusicLayout.drill
        ? MusicLayout.browser
        : _viewSettings.musicLayout;
    final isMovies = source?.movies ?? false;
    // Tags edited since may have renamed what is picked away: back
    // to everything, rather than an empty list.
    final known = library.artists.toSet();
    if (!known.containsAll(_picks.artists)) {
      _picks.artists = _picks.artists.intersection(known);
      _picks.selected = {};
    }
    final albumsHere = <String>{
      for (final artist
          in _picks.artists.isEmpty ? <String?>[null] : _picks.artists.toList())
        ...library.albums(artist: artist),
    };
    if (!albumsHere.containsAll(_picks.albums)) {
      _picks.albums = _picks.albums.intersection(albumsHere);
      _picks.selected = {};
    }
    final everything = isMovies || video
        ? _filterVideos(
            [
              for (final t in library.search(
                query: _query.text,
              ))
                if (!_viewSettings.hideWatched || (t.progress ?? 0) < 1) t,
            ],
            _viewSettings.videoFilter,
            shows: video,
          )
        : library.search(query: _query.text);
    final inLists = {
      for (final name in _picks.lists) ...?source?.lists[name],
    };
    final unsorted = [
      for (final track in everything)
        if ((_picks.artists.isEmpty || _picks.artists.contains(track.artist)) &&
            (_picks.albums.isEmpty || _picks.albums.contains(track.album)) &&
            (!isMovies ||
                ((_picks.categories.isEmpty ||
                        track.genres.any(
                          _picks.categories.contains,
                        )) &&
                    (_picks.lists.isEmpty || inLists.contains(track.path)))))
          track,
    ];
    // Sorted as the headings say, else as the library has them.
    final sortedBy = _viewSettings.musicSortColumn;
    final byDate =
        (isMovies || video) && _viewSettings.videoSort != VideoSort.name;
    final sortedTracks = sortedBy == null
        ? unsorted
        : LibraryColumn.sorted(
            unsorted,
            sortedBy,
            _viewSettings.musicSortAscending,
            ratingOf: _ratingOf,
          );
    // Movies the most recent first when asked; a
    // show's episodes stay in their order, the shows
    // follow the date of their latest episode.
    final dates = video
        ? _showDates(unsorted, _viewSettings.videoSort)
        : const <String, DateTime?>{};
    DateTime? dateOf(TrackTags t) =>
        video ? dates[t.artist] : _videoDate(t, _viewSettings.videoSort);
    final tracks = !byDate
        ? sortedTracks
        : ([...sortedTracks]..sort((a, b) {
            final x = dateOf(a);
            final y = dateOf(b);
            if (x == null && y == null) return 0;
            if (x == null) return 1;
            if (y == null) return -1;
            return y.compareTo(x);
          }));
    // While scanning: the progress, or the question after Escape.
    final Widget scanStatus = _cancelPrompt != null
        ? Text(
            widget.localizations.mlCancelPrompt,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          )
        : ScanningText(
            localizations: widget.localizations,
            count: library.scanned,
          );
    final paths = [for (final t in tracks) t.path];
    _navPaths = paths;
    // Selected tracks that a new search hid are not selected.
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
    return _MusicRows(
      library: library,
      source: source,
      layout: layout,
      isMovies: isMovies,
      video: video,
      tracks: tracks,
      paths: paths,
      target: target,
      scanStatus: scanStatus,
      dateOf: dateOf,
      everything: everything,
      dates: dates,
    );
  }

  /// The one pane a phone shows, for music, movies and shows.
  Widget _compactMusic(_MusicRows rows) {
    final colors = widget.colors;
    final library = rows.library;
    final source = rows.source;
    final isMovies = rows.isMovies;
    final video = rows.video;
    final tracks = rows.tracks;
    final paths = rows.paths;
    final l = widget.localizations;
    String? musicLabel(LibraryColumn c) => switch (c) {
      LibraryColumn.artist => l.mlColumnArtist,
      LibraryColumn.album => l.mlColumnAlbum,
      LibraryColumn.number => l.mlColumnNumber,
      LibraryColumn.title => l.mlColumnTitle,
      LibraryColumn.length => l.mlColumnLength,
      LibraryColumn.genre => l.mlColumnGenre,
      LibraryColumn.rating => l.mlColumnRating,
      _ => null,
    };
    _panels.names = const ["tracks"];
    _panels.rows = {};
    _panels.focus = "tracks";
    final entries = isMovies || video
        ? <_MenuEntry>[
            for (final sort in VideoSort.values)
              _MenuEntry(
                label: switch (sort) {
                  VideoSort.name => l.mlVideoSortName,
                  VideoSort.watched => l.mlVideoSortWatched,
                  VideoSort.aired => l.mlVideoSortAired,
                  VideoSort.added => l.mlVideoSortAdded,
                },
                active: _viewSettings.videoSort == sort,
                onTap: () => _viewSettings.setVideoSort(sort),
              ),
            const _MenuEntry(
              label: "",
              active: false,
            ),
            for (final filter in VideoFilter.values)
              _MenuEntry(
                label: switch (filter) {
                  VideoFilter.all => l.mlVideoFilterAll,
                  VideoFilter.watching =>
                    video ? l.mlVideoFilterWatching : l.mlVideoFilterInProgress,
                  VideoFilter.unwatched => l.mlVideoFilterUnwatched,
                },
                active: _viewSettings.videoFilter == filter,
                onTap: () => _setVideoFilter(filter),
              ),
            const _MenuEntry(
              label: "",
              active: false,
            ),
            _MenuEntry(
              label: l.mlHideWatched,
              active: _viewSettings.hideWatched,
              onTap: () => _setHideWatched(!_viewSettings.hideWatched),
            ),
          ]
        : <_MenuEntry>[
            for (final column in LibraryColumn.music)
              if (musicLabel(column) case final name?)
                _MenuEntry(
                  label: name,
                  active: _viewSettings.musicSortColumn == column,
                  // The arrow says which way the
                  // column is sorted; choosing it
                  // again reverses it.
                  ascending: _viewSettings.musicSortAscending,
                  onTap: () => _viewSettings.sortMusicBy(column),
                ),
          ];
    return Column(
      children: [
        _CompactBar(
          controller: _query,
          focusNode: _queryFocus,
          colors: colors,
          entries: entries,
        ),
        Expanded(
          child: library.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    library.scanning ? l.mlTrackCount(0) : _emptyText(source),
                  ),
                )
              : _TrackList(
                  controller: _compactScroll,
                  skin: widget.skin,
                  tracks: tracks,
                  colors: colors,
                  selected: _picks.selected,
                  onSelect: (path) => _picks.selectTrack(path, paths),
                  onPlay: (path) => widget.onPlay([path]),
                  onContextMenu: (path) => _trackMenu(path, paths),
                ),
        ),
      ],
    );
  }

  /// The search field with its sorting, layout and video controls.
  Widget _musicSearchRow(_MusicRows rows, BoxConstraints outer) {
    final colors = widget.colors;
    final layout = rows.layout;
    final isMovies = rows.isMovies;
    final video = rows.video;
    return _SearchRow(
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
              isMovies
                  ? _viewSettings.movieColumns
                  : video
                  ? _viewSettings.showColumns
                  : _viewSettings.musicColumns,
              _viewSettings.musicSortColumn,
              _viewSettings.musicSortAscending,
              _viewSettings.sortMusicBy,
              music: true,
              arrow: false,
            ),
      sortAscending: _viewSettings.musicSortAscending,
      onFlipSort: () => _update(() {
        _viewSettings.musicSortAscending = !_viewSettings.musicSortAscending;
        _remember();
      }),
      tools: _tools(
        _sortButton(
          isMovies
              ? _viewSettings.movieColumns
              : video
              ? _viewSettings.showColumns
              : _viewSettings.musicColumns,
          _viewSettings.musicSortColumn,
          _viewSettings.musicSortAscending,
          _viewSettings.sortMusicBy,
          music: true,
        ),
      ),
      trailing: isMovies || video
          ? _VideoControls(
              colors: colors,
              localizations: widget.localizations,
              sort: _viewSettings.videoSort,
              filter: _viewSettings.videoFilter,
              shows: video,
              hide: _viewSettings.hideWatched,
              hideLabel: widget.localizations.mlHideWatched,
              hideTip: widget.localizations.mlHideWatchedTip,
              onHide: _setHideWatched,
              onSort: _viewSettings.setVideoSort,
              onFilter: _setVideoFilter,
              onShowChoices: widget.onShowChoices,
            )
          : null,
      leading: _LayoutButtons(
        colors: colors,
        localizations: widget.localizations,
        layout: layout,
        layouts: isMovies
            ? const [
                MusicLayout.tracks,
                MusicLayout.split,
                MusicLayout.covers,
              ]
            : video
            ? const [
                MusicLayout.tracks,
                MusicLayout.browser,
                MusicLayout.split,
                MusicLayout.covers,
              ]
            : MusicLayout.values,
        kind: isMovies
            ? _LayoutKind.movies
            : video
            ? _LayoutKind.shows
            : _LayoutKind.music,
        coverSize: _coverSize(
          isMovies
              ? "movies"
              : video
              ? "shows"
              : "music",
          isMovies ? CoverGrid.defaultTileWidth : 92,
        ),
        onCoverSize: (size) => _viewSettings.setCoverSize(
          isMovies
              ? "movies"
              : video
              ? "shows"
              : "music",
          size,
        ),
        onLayout: _setLayout,
      ),
    );
  }

  /// The panes of the chosen layout, with the details panel.
  Widget _musicPanes(_MusicRows rows) {
    final colors = widget.colors;
    final everything = rows.everything;
    final library = rows.library;
    final layout = rows.layout;
    final isMovies = rows.isMovies;
    final video = rows.video;
    return Expanded(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Neither side gets narrower than the artists
          // pane starts out.
          final widest = max(
            _LibraryViewState._minPaneWidth,
            constraints.maxWidth -
                (widget.touch ? _touchDividerWidth : _PaneDivider.width) -
                _LibraryViewState._minPaneWidth,
          );
          final browserWidth = _viewSettings.browserWidth.clamp(
            _LibraryViewState._minPaneWidth,
            widest,
          );
          final Widget plainContent = _musicTrackTable(rows);
          final Widget content = _PaneFocus(
            id: "tracks",
            focus: _panels.focus,
            onFocus: _panels.focusOn,
            colors: colors,
            child: plainContent,
          );
          final splitPanels = _musicSplitPanels(rows, constraints);
          // The panels the arrow keys move between.
          // The drill-down's panels: the artists, the albums
          // of those picked (when there is more than one to
          // pick from) and the tracks.
          final drillArtists = layout == MusicLayout.drill
              ? library.artistsMatching(_query.text)
              : const <String>[];
          final drillAlbums = layout == MusicLayout.drill
              ? [
                  if (_picks.artists.isEmpty)
                    ...library.albums(
                      query: _query.text,
                    )
                  else
                    for (final name in drillArtists)
                      if (_picks.artists.contains(name))
                        ...library.albums(
                          artist: name,
                          query: _query.text,
                        ),
                ]
              : const <String>[];
          final drillHasAlbums = drillAlbums.toSet().length > 1;
          _panels.names = switch (layout) {
            MusicLayout.tracks => const ["tracks"],
            MusicLayout.drill => [
              "artists",
              if (drillHasAlbums) "albums",
              "tracks",
            ],
            MusicLayout.browser => const [
              "browser",
              "tracks",
            ],
            MusicLayout.split =>
              isMovies
                  ? const [
                      "categories",
                      "lists",
                      "tracks",
                    ]
                  : const [
                      "artists",
                      "albums",
                      "tracks",
                    ],
            MusicLayout.covers =>
              isMovies
                  ? const [
                      "categories",
                      "lists",
                      "covers",
                    ]
                  : video
                  ? const [
                      "showCovers",
                      "seasonCovers",
                      "episodeCovers",
                    ]
                  : const [
                      "artistCovers",
                      "albumCovers",
                      "tracks",
                    ],
          };
          _panels.rows = {
            for (final panel in splitPanels ?? const <_PanelSpec>[])
              panel.id: [
                for (final row in panel.rows)
                  (
                    selected: row.selected,
                    pick: row.onTap,
                  ),
              ],
          };
          if (!_panels.names.contains(_panels.focus)) {
            _panels.focus = _panels.names.contains("tracks")
                ? "tracks"
                : _panels.names.last;
          }
          List<String>? pagedLabels(
            String a,
            String b,
            String c,
          ) => widget.sourcesOnTop && constraints.maxWidth < _pagedBelow
              ? [a, b, c]
              : null;
          final Widget browserPane = _PaneFocus(
            key: _panels.keyOf("browser"),
            id: "browser",
            focus: _panels.focus,
            onFocus: _panels.focusOn,
            colors: colors,
            child: _BrowserList(
              controller: _panels.scrollOf(
                "browser",
              ),
              onRows: (rows) => _panels.rows["browser"] = [
                for (final row in rows)
                  (
                    selected: row.selected,
                    pick: row.onTap,
                  ),
              ],
              skin: widget.skin,
              colors: colors,
              allArtists: widget.localizations.mlAllArtists,
              allAlbums: widget.localizations.mlAllAlbums,
              library: library,
              query: _query.text,
              artists: _picks.artists,
              albums: _picks.albums,
              onAll: () {
                _picks.pickAll();
                _showTracks();
              },
              onArtist: (name, names) {
                _picks.pickArtist(name, names);
                _showTracks();
              },
              onAlbum: (artist, title, titles) {
                _picks.pickAlbum(artist, title, titles);
                _showTracks();
              },
              onArtistMenu: (artist) => widget.onContextMenu([
                for (final t in everything)
                  if (t.artist == artist) t.path,
              ]),
              onAlbumMenu:
                  (
                    artist,
                    album,
                  ) => widget.onContextMenu(
                    [
                      for (final t in everything)
                        if (t.album == album &&
                            (artist == null || t.artist == artist))
                          t.path,
                    ],
                  ),
            ),
          );
          Widget drillPane(
            String id,
            List<_BrowserRow> rows,
          ) {
            _panels.rows[id] = [
              for (final row in rows)
                (
                  selected: row.selected,
                  pick: row.onTap,
                ),
            ];
            return _PaneFocus(
              key: _panels.keyOf(id),
              id: id,
              focus: _panels.focus,
              onFocus: _panels.focusOn,
              colors: colors,
              child: _SkinList(
                skin: widget.skin,
                colors: colors,
                controller: _panels.scrollOf(id),
                itemCount: rows.length,
                itemBuilder: (context, i) => _BrowserItem(
                  row: rows[i],
                  colors: colors,
                ),
              ),
            );
          }

          final kit = _PaneKit(
            rows: rows,
            constraints: constraints,
            widest: widest,
            browserWidth: browserWidth,
            content: content,
            splitPanels: splitPanels,
            pagedLabels: pagedLabels,
            browserPane: browserPane,
            drillPane: drillPane,
            drillArtists: drillArtists,
            drillAlbums: drillAlbums,
            drillHasAlbums: drillHasAlbums,
          );
          final Widget row = switch (layout) {
            MusicLayout.tracks => content,
            MusicLayout.drill => _DrillLayout(host: _host, kit: kit),
            MusicLayout.covers when isMovies => _MovieCoversLayout(
              host: _host,
              kit: kit,
            ),
            MusicLayout.covers when video => _ShowCoversLayout(
              host: _host,
              kit: kit,
            ),
            MusicLayout.covers => _MusicCoversLayout(host: _host, kit: kit),
            MusicLayout.browser => _BrowserLayout(host: _host, kit: kit),
            MusicLayout.split => _SplitLayout(host: _host, kit: kit),
          };
          return _withDetails(rows, constraints, row);
        },
      ),
    );
  }

  /// The tracks, as a table.
  Widget _musicTrackTable(_MusicRows rows) {
    final colors = widget.colors;
    final library = rows.library;
    final source = rows.source;
    final isMovies = rows.isMovies;
    final video = rows.video;
    final tracks = rows.tracks;
    final paths = rows.paths;
    return library.isEmpty
        ? Padding(
            padding: const EdgeInsets.all(6),
            // The progress is in the status row.
            child: Text(
              library.scanning
                  ? widget.localizations.mlTrackCount(0)
                  : _emptyText(source),
            ),
          )
        : _TrackTable(
            key: _musicTable,
            music: true,
            skin: widget.skin,
            colors: colors,
            localizations: widget.localizations,
            tracks: tracks,
            selected: _picks.selected,
            onSelect: (path) => _picks.selectTrack(path, paths),
            onPlay: (path) => widget.onPlay([path]),
            onContextMenu: (path) => _trackMenu(path, paths),
            sortColumn: _viewSettings.musicSortColumn,
            sortAscending: _viewSettings.musicSortAscending,
            onSort: _viewSettings.sortMusicBy,
            columns: isMovies
                ? _viewSettings.movieColumns
                : video
                ? [
                    // One show or season
                    // needs no column
                    // to say which.
                    for (final c in _viewSettings.showColumns)
                      if (!(c == LibraryColumn.showName &&
                              _picks.artists.length == 1) &&
                          !(c == LibraryColumn.season &&
                              _picks.albums.length == 1))
                        c,
                  ]
                : _viewSettings.musicColumns,
            widths: _widths,
            onMoveColumn: (moved, target) => _viewSettings.moveColumn(
              moved,
              target,
              music: true,
              movies: isMovies,
              shows: video,
            ),
            onResizeColumn: _viewSettings.resizeColumn,
            onResetColumn: _viewSettings.resetColumn,
          );
  }

  /// The panels of the split layout, or none for the others.
  List<_PanelSpec>? _musicSplitPanels(
    _MusicRows rows,
    BoxConstraints constraints,
  ) {
    final source = rows.source;
    final layout = rows.layout;
    final isMovies = rows.isMovies;
    final video = rows.video;
    final everything = rows.everything;
    final dates = rows.dates;
    return (layout == MusicLayout.split || layout == MusicLayout.covers) &&
            isMovies
        ? _moviePanels(
            widget.localizations,
            everything,
            source?.lists ?? const {},
            sorts: _viewSettings.panelSorts,
            onSort: _viewSettings.sortPanel,
            categories: _picks.categories,
            lists: _picks.lists,
            onCategory: _picks.pickCategory,
            onAllCategories: _picks.pickNoCategories,
            onList: _picks.pickList,
            onAllLists: _picks.pickNoLists,
            onMenu: widget.onContextMenu,
          )
        : layout == MusicLayout.split
        ? _musicPanels(
            widget.localizations,
            _MusicStats.of(
              everything,
              _picks.artists,
            ),
            onMenu: (panel, name) => _panelMenu(
              panel,
              name,
              everything,
            ),
            sorts: _viewSettings.panelSorts,
            onSort: _viewSettings.sortPanel,
            artists: _picks.artists,
            albums: _picks.albums,
            onAll: _picks.pickAll,
            onArtist: _picks.pickArtist,
            onAlbum: _picks.pickAlbumOnly,
            onAllAlbums: _picks.pickNoAlbums,
            shows: video,
            unwatchedShows: video
                ? _unwatched(
                    everything,
                    (t) => t.artist,
                  )
                : null,
            unwatchedSeasons: video
                ? _unwatched(
                    everything,
                    (t) => t.album,
                    only: (t) =>
                        _picks.artists.isEmpty ||
                        _picks.artists.contains(
                          t.artist,
                        ),
                  )
                : null,
            showDates: video && _viewSettings.videoSort != VideoSort.name
                ? dates
                : null,
          )
        : null;
  }

  /// [row] with the panel of details under it, when there is room.
  Widget _withDetails(
    _MusicRows rows,
    BoxConstraints constraints,
    Widget row,
  ) {
    final colors = widget.colors;
    final library = rows.library;
    final tracks = rows.tracks;
    final details =
        library.isEmpty ||
            (widget.touch && constraints.maxHeight < _touchDetailsBelow)
        ? null
        : _musicDetails(tracks);
    if (details == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: row),
        _DetailsPanel(
          key: ValueKey(details.cover?.key),
          details: details,
          onSeek: null,
          colors: colors,
          label: widget.localizations.mlDetails,
          maxHeight: constraints.maxHeight / 2,
          totalMax: max(
            0,
            constraints.maxHeight * 0.6 - 21,
          ),
          collapsed: _viewSettings.coverCollapsed,
          extra: _viewSettings.detailsExtra,
          onGrow: _viewSettings.growDetails,
          onOpenArtwork: widget.onOpenArtwork == null
              ? null
              : (image) => widget.onOpenArtwork!(
                  details.title,
                  image,
                ),
          onToggle: _viewSettings.toggleCover,
        ),
      ],
    );
  }

  /// The count of tracks and the Play and Add buttons.
  Widget _musicStatusRow(_MusicRows rows) {
    final colors = widget.colors;
    final library = rows.library;
    final tracks = rows.tracks;
    final target = rows.target;
    final scanStatus = rows.scanStatus;
    return _StatusRow(
      localizations: widget.localizations,
      buttonBuilder: widget.buttonBuilder,
      colors: colors,
      status: library.scanning
          ? scanStatus
          : Text(
              _status(tracks),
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
    );
  }
}
