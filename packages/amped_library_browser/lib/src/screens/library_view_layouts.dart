part of "library_view.dart";

/// What the layouts of the music, movie and show panes ask of the Media
/// Library window besides what they are given: how it is set up, what is
/// picked, and the covers and panels it draws for them.
abstract interface class _LayoutHost {
  LibraryView get view;
  PlEditConfig get colors;
  ClassicSkinData? get skin;
  AppLocalizations get localizations;
  bool get sourcesOnTop;
  void Function(List<String> paths) get onContextMenu;

  /// Runs a change to the window's state and draws again.
  void update(VoidCallback change);

  /// The paths of the tracks listed, in order, which the arrow keys move
  /// through.
  List<String> get navPaths;
  set navPaths(List<String> paths);

  /// How a saved playlist scrolls.
  ScrollController get playlistScroll;

  /// Opens the menu of the track at [path] among [paths].
  void trackMenu(
    String path,
    List<String> paths, [
    void Function(List<String> picked)? show,
  ]);

  /// The rows of the play statistics list [list].
  List<PlayRow> statRows(PlayList list);

  /// The search field and its focus.
  TextEditingController get query;
  FocusNode get queryFocus;

  /// The table of the episodes, which the arrow keys scroll.
  GlobalKey<_TrackTableState> get podcastTable;

  /// The widths of the columns, as shown.
  Map<LibraryColumn, double> get widths;

  /// The rating of [track], as the ratings have it.
  int ratingOf(TrackTags track);

  /// What an empty [source] says.
  String emptyText(LibrarySource? source);

  /// Opens the context menu for the tracks of a row of a panel.
  void panelMenu(String panel, String name, List<TrackTags> all);

  /// Lays the audiobooks or podcasts out as [layout].
  void setBookLayout(MusicLayout layout);

  /// What to sort by, as the headings do, for where they are swiped out of
  /// sight.
  List<NativeMenuItem> sortChoices(
    List<LibraryColumn> columns,
    LibraryColumn? sorted,
    bool ascending,
    ValueChanged<LibraryColumn> onSort, {
    bool music = false,
    bool audiobooks = false,
    bool arrow = true,
  });

  /// By touch: the button that opens [sortChoices].
  Widget sortButton(
    List<LibraryColumn> columns,
    LibraryColumn? sorted,
    bool ascending,
    ValueChanged<LibraryColumn> onSort, {
    bool music = false,
    bool audiobooks = false,
  });

  /// By touch: the buttons beside the layout buttons of the source shown.
  List<Widget> tools(Widget sort);

  /// Set for a moment after the first Escape of a scan.
  Timer? get cancelPrompt;

  /// Scrolls the track list of the compact layout.
  ScrollController get compactScroll;

  /// The table of music tracks, which the arrow keys scroll.
  GlobalKey<_TrackTableState> get musicTable;

  /// Leaves out what was watched, or not.
  void setHideWatched(bool hide);

  /// Shows only the videos of [filter].
  void setVideoFilter(VideoFilter filter);

  /// Lays music, movies or shows out as [layout].
  void setLayout(MusicLayout layout);

  _Picks get picks;
  _Panels get panels;

  /// How the view is sorted, laid out and filtered, including how the split
  /// layout shares its room.
  _ViewSettings get viewSettings;

  /// The size of the covers of [kind], or [fallback] when never changed.
  double coverSize(String kind, double fallback);
  Widget coverGrid(
    List<CoverItem> items,
    PlEditConfig colors, {
    String id,
    double tileWidth,
  });
  Widget coverColumns(
    List<Widget?> all,
    PlEditConfig colors, {
    List<int>? flex,
    List<String>? labels,
  });
  Widget? albumGrid(
    PlEditConfig colors, {
    required List<TrackTags> all,
    required bool shows,
    required String id,
    required double size,
  });
  List<CoverItem> artistTiles(List<TrackTags> all, {required bool shows});
  List<CoverItem> episodeTiles(List<TrackTags> tracks, List<String> paths);
  List<CoverItem> coverItems(
    List<TrackTags> all,
    List<String> paths, {
    required bool books,
    required bool podcasts,
    required bool movies,
    required bool shows,
  });
  Widget paged(PlEditConfig colors, List<Widget> pages, List<String> labels);

  /// The heading of a panel that shows what is [picked], or [all].
  String pickedOr(Set<String> picked, String all);

  /// By phone, the artists and albums are a page beside the tracks: opens the
  /// tracks, or the next page.
  void showTracks();
  void nextBrowsePage();

  /// Drags the divider of the browser pane by [dx], within [widest].
  void dragBrowser(double dx, double widest);
}

/// The Media Library window, as the layouts see it.
class _StateHost implements _LayoutHost {
  _StateHost(this._state);

  final _LibraryViewState _state;

  @override
  LibraryView get view => _state.widget;
  @override
  PlEditConfig get colors => _state.widget.colors;
  @override
  ClassicSkinData? get skin => _state.widget.skin;
  @override
  AppLocalizations get localizations => _state.widget.localizations;
  @override
  bool get sourcesOnTop => _state.widget.sourcesOnTop;
  @override
  void Function(List<String> paths) get onContextMenu =>
      _state.widget.onContextMenu;

  @override
  void update(VoidCallback change) => _state._update(change);
  @override
  List<String> get navPaths => _state._navPaths;
  @override
  set navPaths(List<String> paths) => _state._navPaths = paths;
  @override
  ScrollController get playlistScroll => _state._playlistScroll;
  @override
  void trackMenu(
    String path,
    List<String> paths, [
    void Function(List<String> picked)? show,
  ]) => _state._trackMenu(path, paths, show);
  @override
  List<PlayRow> statRows(PlayList list) => _state._statRows(list);

  @override
  TextEditingController get query => _state._query;
  @override
  FocusNode get queryFocus => _state._queryFocus;
  @override
  GlobalKey<_TrackTableState> get podcastTable => _state._podcastTable;
  @override
  Map<LibraryColumn, double> get widths => _state._widths;
  @override
  int ratingOf(TrackTags track) => _state._ratingOf(track);
  @override
  String emptyText(LibrarySource? source) => _state._emptyText(source);
  @override
  void panelMenu(String panel, String name, List<TrackTags> all) =>
      _state._panelMenu(panel, name, all);
  @override
  void setBookLayout(MusicLayout layout) => _state._setBookLayout(layout);
  @override
  List<NativeMenuItem> sortChoices(
    List<LibraryColumn> columns,
    LibraryColumn? sorted,
    bool ascending,
    ValueChanged<LibraryColumn> onSort, {
    bool music = false,
    bool audiobooks = false,
    bool arrow = true,
  }) => _state._sortChoices(
    columns,
    sorted,
    ascending,
    onSort,
    music: music,
    audiobooks: audiobooks,
    arrow: arrow,
  );
  @override
  Widget sortButton(
    List<LibraryColumn> columns,
    LibraryColumn? sorted,
    bool ascending,
    ValueChanged<LibraryColumn> onSort, {
    bool music = false,
    bool audiobooks = false,
  }) => _state._sortButton(
    columns,
    sorted,
    ascending,
    onSort,
    music: music,
    audiobooks: audiobooks,
  );
  @override
  List<Widget> tools(Widget sort) => _state._tools(sort);

  @override
  Timer? get cancelPrompt => _state._cancelPrompt;
  @override
  ScrollController get compactScroll => _state._compactScroll;
  @override
  GlobalKey<_TrackTableState> get musicTable => _state._musicTable;
  @override
  void setHideWatched(bool hide) => _state._setHideWatched(hide);
  @override
  void setVideoFilter(VideoFilter filter) => _state._setVideoFilter(filter);
  @override
  void setLayout(MusicLayout layout) => _state._setLayout(layout);

  @override
  _Picks get picks => _state._picks;
  @override
  _Panels get panels => _state._panels;

  @override
  _ViewSettings get viewSettings => _state._viewSettings;

  @override
  double coverSize(String kind, double fallback) =>
      _state._coverSize(kind, fallback);
  @override
  Widget coverGrid(
    List<CoverItem> items,
    PlEditConfig colors, {
    String id = "covers",
    double tileWidth = CoverGrid.defaultTileWidth,
  }) => _state._coverGrid(items, colors, id: id, tileWidth: tileWidth);
  @override
  Widget coverColumns(
    List<Widget?> all,
    PlEditConfig colors, {
    List<int>? flex,
    List<String>? labels,
  }) => _state._coverColumns(all, colors, flex: flex, labels: labels);
  @override
  Widget? albumGrid(
    PlEditConfig colors, {
    required List<TrackTags> all,
    required bool shows,
    required String id,
    required double size,
  }) => _state._albumGrid(colors, all: all, shows: shows, id: id, size: size);
  @override
  List<CoverItem> artistTiles(List<TrackTags> all, {required bool shows}) =>
      _state._artistTiles(all, shows: shows);
  @override
  List<CoverItem> episodeTiles(List<TrackTags> tracks, List<String> paths) =>
      _state._episodeTiles(tracks, paths);
  @override
  List<CoverItem> coverItems(
    List<TrackTags> all,
    List<String> paths, {
    required bool books,
    required bool podcasts,
    required bool movies,
    required bool shows,
  }) => _state._coverItems(
    all,
    paths,
    books: books,
    podcasts: podcasts,
    movies: movies,
    shows: shows,
  );
  @override
  Widget paged(PlEditConfig colors, List<Widget> pages, List<String> labels) =>
      _state._paged(colors, pages, labels);

  @override
  String pickedOr(Set<String> picked, String all) =>
      _state._pickedOr(picked, all);

  @override
  void showTracks() => _state._showTracks();
  @override
  void nextBrowsePage() => _state._browsePage.advance();

  @override
  void dragBrowser(double dx, double widest) => _state._update(() {
    // From the width as it is now: several moves can arrive before the next
    // build.
    _state._viewSettings.browserWidth =
        (_state._viewSettings.browserWidth.clamp(
                  _LibraryViewState._minPaneWidth,
                  widest,
                ) +
                dx)
            .clamp(_LibraryViewState._minPaneWidth, widest);
    _state._remember();
  });
}

/// The drill-down: artists, then albums, then tracks.
class _DrillLayout extends StatelessWidget {
  const _DrillLayout({required this.host, required this.kit});

  final _LayoutHost host;
  final _PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final drillPane = kit.drillPane;
    final colors = host.colors;
    final everything = kit.rows.everything;
    final tracks = kit.rows.tracks;
    final content = kit.content;
    final pagedLabels = kit.pagedLabels;
    final drillArtists = kit.drillArtists;
    final drillAlbums = kit.drillAlbums;
    final drillHasAlbums = kit.drillHasAlbums;
    return host.coverColumns(
      [
        drillPane("artists", [
          _BrowserRow(
            host.localizations.mlAllArtists,
            0,
            host.picks.artists.isEmpty,
            () {
              host.picks.pickAll();
              host.showTracks();
            },
          ),
          for (final name in drillArtists)
            _BrowserRow(
              name,
              0,
              host.picks.artists.contains(name),
              () {
                host.picks.pickArtist(name, drillArtists);
                host.nextBrowsePage();
              },
              onSecondaryTap: () {
                if (!host.picks.artists.contains(name)) {
                  host.picks.pickArtist(
                    name,
                    drillArtists,
                  );
                }
                host.onContextMenu([
                  for (final t in everything)
                    if (t.artist == name) t.path,
                ]);
              },
            ),
        ]),
        if (drillHasAlbums)
          drillPane("albums", [
            _BrowserRow(
              host.localizations.mlAllAlbums,
              0,
              host.picks.albums.isEmpty,
              () {
                host.picks.pickNoAlbums();
                host.showTracks();
              },
            ),
            for (final title in drillAlbums.toSet())
              _BrowserRow(
                title,
                0,
                host.picks.albums.contains(title),
                () {
                  host.picks.pickAlbumOnly(
                    title,
                    drillAlbums,
                  );
                  host.nextBrowsePage();
                },
                onSecondaryTap: () {
                  if (!host.picks.albums.contains(
                    title,
                  )) {
                    host.picks.pickAlbumOnly(
                      title,
                      drillAlbums,
                    );
                  }
                  host.onContextMenu([
                    for (final t in everything)
                      if (t.album == title &&
                          (host.picks.artists.isEmpty ||
                              host.picks.artists.contains(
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
        host.pickedOr(
          host.picks.artists,
          host.localizations.mlAllArtists,
        ),
        host.pickedOr(
          host.picks.albums,
          host.localizations.mlAllAlbums,
        ),
        host.localizations.mlTrackCount(
          tracks.length,
        ),
      ),
    );
  }
}

/// One list of artists and albums beside the tracks.
class _BrowserLayout extends StatelessWidget {
  const _BrowserLayout({required this.host, required this.kit});

  final _LayoutHost host;
  final _PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final colors = host.colors;
    final tracks = kit.rows.tracks;
    final constraints = kit.constraints;
    final widest = kit.widest;
    final browserWidth = kit.browserWidth;
    final content = kit.content;
    final browserPane = kit.browserPane;
    return host.sourcesOnTop && constraints.maxWidth < _pagedBelow
        ? host.paged(
            colors,
            [browserPane, content],
            [
              host.pickedOr(
                {
                  ...host.picks.artists,
                  ...host.picks.albums,
                },
                host.localizations.mlAllArtists,
              ),
              host.localizations.mlTrackCount(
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
                onDrag: (dx) => host.dragBrowser(dx, widest),
              ),
              Expanded(child: content),
            ],
          );
  }
}

/// Panels of the library's groups above the tracks.
class _SplitLayout extends StatelessWidget {
  const _SplitLayout({required this.host, required this.kit});

  final _LayoutHost host;
  final _PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final colors = host.colors;
    final isMovies = kit.rows.isMovies;
    final content = kit.content;
    final splitPanels = kit.splitPanels;
    return _SplitPanels(
      skin: host.skin,
      colors: colors,
      panels: splitPanels!,
      weights: host.viewSettings.splitShares[isMovies ? "movies" : "music"],
      onWeights: (divider, moved, width, leasts) =>
          host.viewSettings.resizePanels(
            isMovies ? "movies" : "music",
            2,
            divider,
            moved,
            width,
            leasts,
          ),
      fraction: host.viewSettings.splitFraction,
      onMoved: host.viewSettings.moveSplit,
      focus: host.panels.focus,
      onFocus: host.panels.focusOn,
      scrollOf: host.panels.scrollOf,
      keyOf: host.panels.keyOf,
      bottom: content,
    );
  }
}

/// Movie panels over a grid of covers.
class _MovieCoversLayout extends StatelessWidget {
  const _MovieCoversLayout({required this.host, required this.kit});

  final _LayoutHost host;
  final _PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final colors = host.colors;
    final tracks = kit.rows.tracks;
    final paths = kit.rows.paths;
    final splitPanels = kit.splitPanels;
    return _SplitPanels(
      skin: host.skin,
      colors: colors,
      panels: splitPanels!,
      weights: host.viewSettings.splitShares["movies"],
      onWeights:
          (
            divider,
            moved,
            width,
            leasts,
          ) => host.viewSettings.resizePanels(
            "movies",
            2,
            divider,
            moved,
            width,
            leasts,
          ),
      fraction: host.viewSettings.splitFraction,
      onMoved: host.viewSettings.moveSplit,
      focus: host.panels.focus,
      onFocus: host.panels.focusOn,
      scrollOf: host.panels.scrollOf,
      keyOf: host.panels.keyOf,
      bottom: host.coverGrid(
        host.coverItems(
          tracks,
          paths,
          books: false,
          podcasts: false,
          movies: true,
          shows: false,
        ),
        colors,
        tileWidth: host.coverSize(
          "movies",
          CoverGrid.defaultTileWidth,
        ),
      ),
    );
  }
}

/// Covers of shows, seasons and episodes.
class _ShowCoversLayout extends StatelessWidget {
  const _ShowCoversLayout({required this.host, required this.kit});

  final _LayoutHost host;
  final _PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final colors = host.colors;
    final everything = kit.rows.everything;
    final tracks = kit.rows.tracks;
    final paths = kit.rows.paths;
    final pagedLabels = kit.pagedLabels;
    return host.coverColumns(
      [
        host.coverGrid(
          host.artistTiles(
            everything,
            shows: true,
          ),
          colors,
          id: "showCovers",
          tileWidth: host.coverSize(
            "shows",
            92,
          ),
        ),
        ?host.albumGrid(
          colors,
          all: everything,
          shows: true,
          id: "seasonCovers",
          size: host.coverSize("shows", 92),
        ),
        host.coverGrid(
          host.episodeTiles(tracks, paths),
          colors,
          id: "episodeCovers",
          tileWidth: host.coverSize(
            "shows",
            92,
          ),
        ),
      ],
      colors,
      labels: pagedLabels(
        host.pickedOr(
          host.picks.artists,
          host.localizations.mlColumnShow,
        ),
        host.pickedOr(
          host.picks.albums,
          host.localizations.mlColumnSeasons,
        ),
        host.localizations.mlColumnEpisodes,
      ),
    );
  }
}

/// Covers of artists and albums beside the tracks.
class _MusicCoversLayout extends StatelessWidget {
  const _MusicCoversLayout({required this.host, required this.kit});

  final _LayoutHost host;
  final _PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final colors = host.colors;
    final everything = kit.rows.everything;
    final tracks = kit.rows.tracks;
    final content = kit.content;
    final pagedLabels = kit.pagedLabels;
    return host.coverColumns(
      [
        host.coverGrid(
          host.artistTiles(
            everything,
            shows: false,
          ),
          colors,
          id: "artistCovers",
          tileWidth: host.coverSize(
            "music",
            92,
          ),
        ),
        ?host.albumGrid(
          colors,
          all: everything,
          shows: false,
          id: "albumCovers",
          size: host.coverSize("music", 92),
        ),
        content,
      ],
      colors,
      flex: const [2, 2, 3],
      labels: pagedLabels(
        host.pickedOr(
          host.picks.artists,
          host.localizations.mlAllArtists,
        ),
        host.pickedOr(
          host.picks.albums,
          host.localizations.mlAllAlbums,
        ),
        host.localizations.mlTrackCount(
          tracks.length,
        ),
      ),
    );
  }
}
