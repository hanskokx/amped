part of "library_view.dart";

/// The Media Library window, as the layouts see it.
class StateHost implements LayoutHost {
  StateHost(this._state);

  final LibraryViewState _state;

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
  void update(VoidCallback change) => _state._update(change);
  @override
  List<String> get navPaths => _state._navPaths;
  @override
  set navPaths(List<String> paths) => _state._navPaths = paths;
  @override
  ScrollController get bookmarkScroll => _state._bookmarkScroll;
  @override
  void trackMenu(
    String path,
    List<String> paths, [
    void Function(List<String> picked)? show,
  ]) => _state._trackMenu(path, paths, show);
  @override
  List<PlayRow> statRows(PlayList list) => _state._statRows(list);
  @override
  Widget? get playlistsPanel => switch (_state._playlistsSection(true)) {
    final section? => LibraryPlaylistsPane(state: _state, section: section),
    null => null,
  };
  @override
  RemoteSourceType? sourceTypeOf(String location) =>
      _state._sourceTypeOf(location);

  @override
  TextEditingController get query => _state._query;
  @override
  FocusNode get queryFocus => _state._queryFocus;
  @override
  GlobalKey<TrackTableState> get podcastTable => _state._podcastTable;

  @override
  String? get detailsRequest => _state._detailsRequest;

  @override
  void detailsOpened() => _state._detailsRequest = null;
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
  String? panelKey(String panel) => _state._panelKey(panel);
  @override
  void artworkMenu(String key, List<String> paths, {bool grid = false}) =>
      _state._openMenu(paths, _state._artworkOf(key, grid: grid));
  @override
  VoidCallback? spaceMenu(String key, {bool grid = false}) =>
      _state._spaceMenu(key, grid: grid);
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
  }) => TouchButton(
    key: const ValueKey("library-sort"),
    colors: _state.widget.colors,
    label: _state.widget.localizations.sort,
    onTap: () => _state.widget.onShowChoices?.call(
      sortChoices(
        columns,
        sorted,
        ascending,
        onSort,
        music: music,
        audiobooks: audiobooks,
      ),
    ),
  );
  @override
  List<Widget> tools(Widget sort) => [
    if (_state.widget.onShowChoices != null) sort,
  ];

  @override
  Timer? get cancelPrompt => _state._cancelPrompt;
  @override
  ScrollController get compactScroll => _state._compactScroll;
  @override
  GlobalKey<TrackTableState> get musicTable => _state._musicTable;
  @override
  void setHideWatched(bool hide) => _state._setHideWatched(hide);
  @override
  void setVideoThumbnails(bool show) => _state._setVideoThumbnails(show);
  @override
  void setVideoFilter(VideoFilter filter) => _state._setVideoFilter(filter);
  @override
  void setLayout(MusicLayout layout) => _state._setLayout(layout);

  @override
  Picks get picks => _state._picks;
  @override
  bool get namesUnsettled => _state._namesUnsettled;
  @override
  Panels get panels => _state._panels;

  @override
  ViewSettings get viewSettings => _state._viewSettings;

  @override
  double coverSize(String kind, double fallback) =>
      _state._coverSize(kind, fallback);
  @override
  Widget coverGrid(
    List<CoverItem> items,
    PlEditConfig colors, {
    String id = "covers",
    double tileWidth = CoverGrid.defaultTileWidth,
  }) => CoverGridPane(
    host: this,
    items: items,
    colors: colors,
    id: id,
    tileWidth: tileWidth,
  );
  @override
  Widget coverColumns(
    List<Widget?> all,
    PlEditConfig colors, {
    List<int>? flex,
    List<String>? labels,
  }) => CoverColumns(
    all: all,
    colors: colors,
    touch: _state.widget.touch,
    pagesKey: _state._browsePages,
    pager: _state._browsePage,
    flex: flex,
    labels: labels,
  );
  @override
  Widget? albumGrid(
    PlEditConfig colors, {
    required List<TrackTags> all,
    required bool shows,
    required String id,
    required double size,
  }) {
    final tiles = _state._albumTiles(all, shows: shows);
    // As for the drill-down's list of albums.
    if (tiles.length <= (_state.widget.touch ? 1 : 0)) return null;
    return coverGrid(tiles, colors, id: id, tileWidth: size);
  }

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
  Widget paged(
    PlEditConfig colors,
    List<Widget> pages,
    List<String> labels, {
    List<String?>? badges,
  }) => BrowsePages(
    key: _state._browsePages,
    pager: _state._browsePage,
    colors: colors,
    pages: pages,
    labels: labels,
    badges: badges,
  );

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
                  LibraryViewState.minPaneWidth,
                  widest,
                ) +
                dx)
            .clamp(LibraryViewState.minPaneWidth, widest);
    _state._remember();
  });
}
