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
        ? _movieLayout
        : video && _musicLayout == MusicLayout.drill
        ? MusicLayout.browser
        : _musicLayout;
    final isMovies = source?.movies ?? false;
    // Tags edited since may have renamed what is picked away: back
    // to everything, rather than an empty list.
    final known = library.artists.toSet();
    if (!known.containsAll(_artists)) {
      _artists = _artists.intersection(known);
      _selected = {};
    }
    final albumsHere = <String>{
      for (final artist
          in _artists.isEmpty ? <String?>[null] : _artists.toList())
        ...library.albums(artist: artist),
    };
    if (!albumsHere.containsAll(_albums)) {
      _albums = _albums.intersection(albumsHere);
      _selected = {};
    }
    final everything = isMovies || video
        ? _filterVideos(
            [
              for (final t in library.search(
                query: _query.text,
              ))
                if (!_hideWatched || (t.progress ?? 0) < 1) t,
            ],
            _videoFilter,
            shows: video,
          )
        : library.search(query: _query.text);
    final inLists = {
      for (final name in _lists) ...?source?.lists[name],
    };
    final unsorted = [
      for (final track in everything)
        if ((_artists.isEmpty || _artists.contains(track.artist)) &&
            (_albums.isEmpty || _albums.contains(track.album)) &&
            (!isMovies ||
                ((_categories.isEmpty ||
                        track.genres.any(
                          _categories.contains,
                        )) &&
                    (_lists.isEmpty || inLists.contains(track.path)))))
          track,
    ];
    // Sorted as the headings say, else as the library has them.
    final sortedBy = _musicSortColumn;
    final byDate = (isMovies || video) && _videoSort != VideoSort.name;
    final sortedTracks = sortedBy == null
        ? unsorted
        : LibraryColumn.sorted(
            unsorted,
            sortedBy,
            _musicSortAscending,
            ratingOf: _ratingOf,
          );
    // Movies the most recent first when asked; a
    // show's episodes stay in their order, the shows
    // follow the date of their latest episode.
    final dates = video
        ? _showDates(unsorted, _videoSort)
        : const <String, DateTime?>{};
    DateTime? dateOf(TrackTags t) =>
        video ? dates[t.artist] : _videoDate(t, _videoSort);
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
    if (!shown.containsAll(_selected)) {
      _selected = _selected.intersection(shown);
    }
    final target = _selected.isEmpty
        ? paths
        : [
            for (final path in paths)
              if (_selected.contains(path)) path,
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
    _panes = const ["tracks"];
    _paneRows = {};
    _focusPane = "tracks";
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
                active: _videoSort == sort,
                onTap: () => _setVideoSort(sort),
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
                active: _videoFilter == filter,
                onTap: () => _setVideoFilter(filter),
              ),
            const _MenuEntry(
              label: "",
              active: false,
            ),
            _MenuEntry(
              label: l.mlHideWatched,
              active: _hideWatched,
              onTap: () => _setHideWatched(!_hideWatched),
            ),
          ]
        : <_MenuEntry>[
            for (final column in LibraryColumn.music)
              if (musicLabel(column) case final name?)
                _MenuEntry(
                  label: name,
                  active: _musicSortColumn == column,
                  // The arrow says which way the
                  // column is sorted; choosing it
                  // again reverses it.
                  ascending: _musicSortAscending,
                  onTap: () => _sortMusicBy(column),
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
                  selected: _selected,
                  onSelect: (path) => _selectTrack(path, paths),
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
                  ? _movieColumns
                  : video
                  ? _showColumns
                  : _musicColumns,
              _musicSortColumn,
              _musicSortAscending,
              _sortMusicBy,
              music: true,
              arrow: false,
            ),
      sortAscending: _musicSortAscending,
      onFlipSort: () => _update(() {
        _musicSortAscending = !_musicSortAscending;
        _remember();
      }),
      tools: _tools(
        _sortButton(
          isMovies
              ? _movieColumns
              : video
              ? _showColumns
              : _musicColumns,
          _musicSortColumn,
          _musicSortAscending,
          _sortMusicBy,
          music: true,
        ),
      ),
      trailing: isMovies || video
          ? _VideoControls(
              colors: colors,
              localizations: widget.localizations,
              sort: _videoSort,
              filter: _videoFilter,
              shows: video,
              hide: _hideWatched,
              hideLabel: widget.localizations.mlHideWatched,
              hideTip: widget.localizations.mlHideWatchedTip,
              onHide: _setHideWatched,
              onSort: _setVideoSort,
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
        onCoverSize: (size) => _setCoverSize(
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
          final browserWidth = _browserWidth.clamp(
            _LibraryViewState._minPaneWidth,
            widest,
          );
          final Widget plainContent = _musicTrackTable(rows);
          final Widget content = _PaneFocus(
            id: "tracks",
            focus: _focusPane,
            onFocus: _focusOn,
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
                  if (_artists.isEmpty)
                    ...library.albums(
                      query: _query.text,
                    )
                  else
                    for (final name in drillArtists)
                      if (_artists.contains(name))
                        ...library.albums(
                          artist: name,
                          query: _query.text,
                        ),
                ]
              : const <String>[];
          final drillHasAlbums = drillAlbums.toSet().length > 1;
          _panes = switch (layout) {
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
          _paneRows = {
            for (final panel in splitPanels ?? const <_PanelSpec>[])
              panel.id: [
                for (final row in panel.rows)
                  (
                    selected: row.selected,
                    pick: row.onTap,
                  ),
              ],
          };
          if (!_panes.contains(_focusPane)) {
            _focusPane = _panes.contains("tracks") ? "tracks" : _panes.last;
          }
          List<String>? pagedLabels(
            String a,
            String b,
            String c,
          ) => widget.sourcesOnTop && constraints.maxWidth < _pagedBelow
              ? [a, b, c]
              : null;
          final Widget browserPane = _PaneFocus(
            key: _keyOf("browser"),
            id: "browser",
            focus: _focusPane,
            onFocus: _focusOn,
            colors: colors,
            child: _BrowserList(
              controller: _scrollOf(
                "browser",
              ),
              onRows: (rows) => _paneRows["browser"] = [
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
              artists: _artists,
              albums: _albums,
              onAll: () {
                _pickAll();
                _showTracks();
              },
              onArtist: (name, names) {
                _pickArtist(name, names);
                _showTracks();
              },
              onAlbum: (artist, title, titles) {
                _pickAlbum(artist, title, titles);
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
            _paneRows[id] = [
              for (final row in rows)
                (
                  selected: row.selected,
                  pick: row.onTap,
                ),
            ];
            return _PaneFocus(
              key: _keyOf(id),
              id: id,
              focus: _focusPane,
              onFocus: _focusOn,
              colors: colors,
              child: _SkinList(
                skin: widget.skin,
                colors: colors,
                controller: _scrollOf(id),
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
            MusicLayout.drill => _drillLayout(kit),
            MusicLayout.covers when isMovies => _movieCoversLayout(kit),
            MusicLayout.covers when video => _showCoversLayout(kit),
            MusicLayout.covers => _musicCoversLayout(kit),
            MusicLayout.browser => _browserLayout(kit),
            MusicLayout.split => _splitLayout(kit),
          };
          return _withDetails(rows, constraints, row);
        },
      ),
    );
  }

  /// The drill-down: artists, then albums, then tracks.
  Widget _drillLayout(_PaneKit kit) {
    final drillPane = kit.drillPane;
    final colors = widget.colors;
    final everything = kit.rows.everything;
    final tracks = kit.rows.tracks;
    final content = kit.content;
    final pagedLabels = kit.pagedLabels;
    final drillArtists = kit.drillArtists;
    final drillAlbums = kit.drillAlbums;
    final drillHasAlbums = kit.drillHasAlbums;
    return _coverColumns(
      [
        drillPane("artists", [
          _BrowserRow(
            widget.localizations.mlAllArtists,
            0,
            _artists.isEmpty,
            () {
              _pickAll();
              _showTracks();
            },
          ),
          for (final name in drillArtists)
            _BrowserRow(
              name,
              0,
              _artists.contains(name),
              () {
                _pickArtist(name, drillArtists);
                _browsePage.advance();
              },
              onSecondaryTap: () {
                if (!_artists.contains(name)) {
                  _pickArtist(
                    name,
                    drillArtists,
                  );
                }
                widget.onContextMenu([
                  for (final t in everything)
                    if (t.artist == name) t.path,
                ]);
              },
            ),
        ]),
        if (drillHasAlbums)
          drillPane("albums", [
            _BrowserRow(
              widget.localizations.mlAllAlbums,
              0,
              _albums.isEmpty,
              () {
                _pickNoAlbums();
                _showTracks();
              },
            ),
            for (final title in drillAlbums.toSet())
              _BrowserRow(
                title,
                0,
                _albums.contains(title),
                () {
                  _pickAlbumOnly(
                    title,
                    drillAlbums,
                  );
                  _browsePage.advance();
                },
                onSecondaryTap: () {
                  if (!_albums.contains(
                    title,
                  )) {
                    _pickAlbumOnly(
                      title,
                      drillAlbums,
                    );
                  }
                  widget.onContextMenu([
                    for (final t in everything)
                      if (t.album == title &&
                          (_artists.isEmpty ||
                              _artists.contains(
                                t.artist,
                              )))
                        t.path,
                  ]);
                },
              ),
          ]),
        content,
      ],
      colors,
      flex: const [2, 2, 3],
      labels: pagedLabels(
        _pickedOr(
          _artists,
          widget.localizations.mlAllArtists,
        ),
        _pickedOr(
          _albums,
          widget.localizations.mlAllAlbums,
        ),
        widget.localizations.mlTrackCount(
          tracks.length,
        ),
      ),
    );
  }

  /// One list of artists and albums beside the tracks.
  Widget _browserLayout(_PaneKit kit) {
    final colors = widget.colors;
    final tracks = kit.rows.tracks;
    final constraints = kit.constraints;
    final widest = kit.widest;
    final browserWidth = kit.browserWidth;
    final content = kit.content;
    final browserPane = kit.browserPane;
    return widget.sourcesOnTop && constraints.maxWidth < _pagedBelow
        ? _paged(
            colors,
            [browserPane, content],
            [
              _pickedOr(
                {
                  ..._artists,
                  ..._albums,
                },
                widget.localizations.mlAllArtists,
              ),
              widget.localizations.mlTrackCount(
                tracks.length,
              ),
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: browserWidth,
                child: browserPane,
              ),
              _PaneDivider(
                color: colors.normal.withAlpha(
                  90,
                ),
                onDrag: (dx) => _update(() {
                  // From the width as it is now: several moves
                  // can arrive before the next build.
                  _browserWidth =
                      (_browserWidth.clamp(
                                _LibraryViewState._minPaneWidth,
                                widest,
                              ) +
                              dx)
                          .clamp(
                            _LibraryViewState._minPaneWidth,
                            widest,
                          );
                  _remember();
                }),
              ),
              Expanded(child: content),
            ],
          );
  }

  /// Panels of the library's groups above the tracks.
  Widget _splitLayout(_PaneKit kit) {
    final colors = widget.colors;
    final isMovies = kit.rows.isMovies;
    final content = kit.content;
    final splitPanels = kit.splitPanels;
    return _SplitPanels(
      skin: widget.skin,
      colors: colors,
      panels: splitPanels!,
      weights: _splitShares[isMovies ? "movies" : "music"],
      onWeights: (divider, moved, width, leasts) => _resizePanels(
        isMovies ? "movies" : "music",
        2,
        divider,
        moved,
        width,
        leasts,
      ),
      fraction: _splitFraction,
      onMoved: _moveSplit,
      focus: _focusPane,
      onFocus: _focusOn,
      scrollOf: _scrollOf,
      keyOf: _keyOf,
      bottom: content,
    );
  }

  /// Movie panels over a grid of covers.
  Widget _movieCoversLayout(_PaneKit kit) {
    final colors = widget.colors;
    final tracks = kit.rows.tracks;
    final paths = kit.rows.paths;
    final splitPanels = kit.splitPanels;
    return _SplitPanels(
      skin: widget.skin,
      colors: colors,
      panels: splitPanels!,
      weights: _splitShares["movies"],
      onWeights:
          (
            divider,
            moved,
            width,
            leasts,
          ) => _resizePanels(
            "movies",
            2,
            divider,
            moved,
            width,
            leasts,
          ),
      fraction: _splitFraction,
      onMoved: _moveSplit,
      focus: _focusPane,
      onFocus: _focusOn,
      scrollOf: _scrollOf,
      keyOf: _keyOf,
      bottom: _coverGrid(
        _coverItems(
          tracks,
          paths,
          books: false,
          podcasts: false,
          movies: true,
          shows: false,
        ),
        colors,
        tileWidth: _coverSize(
          "movies",
          CoverGrid.defaultTileWidth,
        ),
      ),
    );
  }

  /// Covers of shows, seasons and episodes.
  Widget _showCoversLayout(_PaneKit kit) {
    final colors = widget.colors;
    final everything = kit.rows.everything;
    final tracks = kit.rows.tracks;
    final paths = kit.rows.paths;
    final pagedLabels = kit.pagedLabels;
    return _coverColumns(
      [
        _coverGrid(
          _artistTiles(
            everything,
            shows: true,
          ),
          colors,
          id: "showCovers",
          tileWidth: _coverSize(
            "shows",
            92,
          ),
        ),
        ?_albumGrid(
          colors,
          all: everything,
          shows: true,
          id: "seasonCovers",
          size: _coverSize("shows", 92),
        ),
        _coverGrid(
          _episodeTiles(tracks, paths),
          colors,
          id: "episodeCovers",
          tileWidth: _coverSize(
            "shows",
            92,
          ),
        ),
      ],
      colors,
      labels: pagedLabels(
        _pickedOr(
          _artists,
          widget.localizations.mlColumnShow,
        ),
        _pickedOr(
          _albums,
          widget.localizations.mlColumnSeasons,
        ),
        widget.localizations.mlColumnEpisodes,
      ),
    );
  }

  /// Covers of artists and albums beside the tracks.
  Widget _musicCoversLayout(_PaneKit kit) {
    final colors = widget.colors;
    final everything = kit.rows.everything;
    final tracks = kit.rows.tracks;
    final content = kit.content;
    final pagedLabels = kit.pagedLabels;
    return _coverColumns(
      [
        _coverGrid(
          _artistTiles(
            everything,
            shows: false,
          ),
          colors,
          id: "artistCovers",
          tileWidth: _coverSize(
            "music",
            92,
          ),
        ),
        ?_albumGrid(
          colors,
          all: everything,
          shows: false,
          id: "albumCovers",
          size: _coverSize("music", 92),
        ),
        content,
      ],
      colors,
      flex: const [2, 2, 3],
      labels: pagedLabels(
        _pickedOr(
          _artists,
          widget.localizations.mlAllArtists,
        ),
        _pickedOr(
          _albums,
          widget.localizations.mlAllAlbums,
        ),
        widget.localizations.mlTrackCount(
          tracks.length,
        ),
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
            selected: _selected,
            onSelect: (path) => _selectTrack(path, paths),
            onPlay: (path) => widget.onPlay([path]),
            onContextMenu: (path) => _trackMenu(path, paths),
            sortColumn: _musicSortColumn,
            sortAscending: _musicSortAscending,
            onSort: _sortMusicBy,
            columns: isMovies
                ? _movieColumns
                : video
                ? [
                    // One show or season
                    // needs no column
                    // to say which.
                    for (final c in _showColumns)
                      if (!(c == LibraryColumn.showName &&
                              _artists.length == 1) &&
                          !(c == LibraryColumn.season && _albums.length == 1))
                        c,
                  ]
                : _musicColumns,
            widths: _widths,
            onMoveColumn: (moved, target) => _moveColumn(
              moved,
              target,
              music: true,
              movies: isMovies,
              shows: video,
            ),
            onResizeColumn: _resizeColumn,
            onResetColumn: _resetColumn,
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
            sorts: _panelSorts,
            onSort: _sortPanel,
            categories: _categories,
            lists: _lists,
            onCategory: _pickCategory,
            onAllCategories: _pickNoCategories,
            onList: _pickList,
            onAllLists: _pickNoLists,
            onMenu: widget.onContextMenu,
          )
        : layout == MusicLayout.split
        ? _musicPanels(
            widget.localizations,
            _MusicStats.of(
              everything,
              _artists,
            ),
            onMenu: (panel, name) => _panelMenu(
              panel,
              name,
              everything,
            ),
            sorts: _panelSorts,
            onSort: _sortPanel,
            artists: _artists,
            albums: _albums,
            onAll: _pickAll,
            onArtist: _pickArtist,
            onAlbum: _pickAlbumOnly,
            onAllAlbums: _pickNoAlbums,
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
                        _artists.isEmpty ||
                        _artists.contains(
                          t.artist,
                        ),
                  )
                : null,
            showDates: video && _videoSort != VideoSort.name ? dates : null,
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
          collapsed: _coverCollapsed,
          extra: _detailsExtra,
          onGrow: _growDetails,
          onOpenArtwork: widget.onOpenArtwork == null
              ? null
              : (image) => widget.onOpenArtwork!(
                  details.title,
                  image,
                ),
          onToggle: _toggleCover,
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
      selected: _selected.length,
      onPlay: () => widget.onPlay(target),
      onEnqueue: () => widget.onEnqueue(target),
    );
  }
}
