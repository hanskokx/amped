import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";
import "package:window_dock/window_dock.dart";

import "../generated/library_browser_localizations.dart";
import "../widgets/cover_grid.dart";
import "../widgets/empty_space_menu.dart";
import "../widgets/select_area.dart";

import "library_view.dart";
import "library_view_browser.dart";
import "library_view_chrome.dart";
import "library_view_compact.dart";
import "library_view_music_body.dart";
import "library_view_panels.dart";
import "library_view_picks.dart";
import "library_view_split.dart";
import "library_view_tracks.dart";
import "library_view_view_settings.dart";

/// What the layouts of the music, movie and show panes ask of the Media
/// Library window besides what they are given: how it is set up, what is
/// picked, and the covers and panels it draws for them.
abstract interface class LayoutHost {
  // widget-method: allowed (the window's own configuration, handed to the layouts as it is; nothing is built)
  LibraryView get view;
  PlEditConfig get colors;
  ClassicSkinData? get skin;
  AppLocalizations get localizations;
  bool get sourcesOnTop;

  /// Runs a change to the window's state and draws again.
  void update(VoidCallback change);

  /// The paths of the tracks listed, in order, which the arrow keys move
  /// through.
  List<String> get navPaths;
  set navPaths(List<String> paths);

  /// How a list of bookmarks scrolls.
  ScrollController get bookmarkScroll;

  /// Opens the menu of the track at [path] among [paths].
  void trackMenu(
    String path,
    List<String> paths, [
    void Function(List<String> picked)? show,
  ]);

  /// The rows of the play statistics list [list].
  List<PlayRow> statRows(PlayList list);

  /// The list of saved playlists, where it is a page or column of the
  /// playlists' own view (the library has its sources above it); else null.
  // widget-method: allowed (the layouts draw these through the host, which tests replace; see test/screens/fake_host.dart)
  Widget? get playlistsPanel;

  /// The kind of server the track at [location] is of, if it is of one.
  RemoteSourceType? sourceTypeOf(String location);

  /// The search field and its focus.
  TextEditingController get query;
  FocusNode get queryFocus;

  /// The table of the episodes, which the arrow keys scroll.
  GlobalKey<TrackTableState> get podcastTable;

  /// The episode whose Details are to open, and called once they have.
  String? get detailsRequest;
  void detailsOpened();

  /// The widths of the columns, as shown.
  Map<LibraryColumn, double> get widths;

  /// The rating of [track], as the ratings have it.
  int ratingOf(TrackTags track);

  /// What an empty [source] says.
  String emptyText(LibrarySource? source);

  /// Opens the context menu for the tracks of a row of a panel.
  void panelMenu(String panel, String name, List<TrackTags> all);

  /// The `PanelKeys` key of the split panel [panel]; null for one without
  /// artwork.
  String? panelKey(String panel);

  /// Opens the menu of [paths] as picked in the panel [key]; a [grid] shows
  /// artwork whatever its look.
  void artworkMenu(String key, List<String> paths, {bool grid = false});

  /// Opens the menu of the empty space of the panel [key]; null where it has
  /// none.
  VoidCallback? spaceMenu(String key, {bool grid = false});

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
  // widget-method: allowed (the layouts draw these through the host, which tests replace; see test/screens/fake_host.dart)
  Widget sortButton(
    List<LibraryColumn> columns,
    LibraryColumn? sorted,
    bool ascending,
    ValueChanged<LibraryColumn> onSort, {
    bool music = false,
    bool audiobooks = false,
  });

  /// By touch: the buttons beside the layout buttons of the source shown.
  // widget-method: allowed (the layouts draw these through the host, which tests replace; see test/screens/fake_host.dart)
  List<Widget> tools(Widget sort);

  /// Set for a moment after the first Escape of a scan.
  Timer? get cancelPrompt;

  /// Scrolls the track list of the compact layout.
  ScrollController get compactScroll;

  /// The table of music tracks, which the arrow keys scroll.
  GlobalKey<TrackTableState> get musicTable;

  /// Leaves out what was watched, or not.
  void setHideWatched(bool hide);

  /// Shows a frame of the video itself for videos without a poster, or not.
  void setVideoThumbnails(bool show);

  /// Shows only the videos of [filter].
  void setVideoFilter(VideoFilter filter);

  /// Lays music, movies or shows out as [layout].
  void setLayout(MusicLayout layout);

  Picks get picks;

  /// Whether how names split is still being read, so picks are left be.
  bool get namesUnsettled;
  Panels get panels;

  /// How the view is sorted, laid out and filtered, including how the split
  /// layout shares its room.
  ViewSettings get viewSettings;

  /// The size of the covers of [kind], or [fallback] when never changed.
  double coverSize(String kind, double fallback);
  // widget-method: allowed (the layouts draw these through the host, which tests replace; see test/screens/fake_host.dart)
  Widget coverGrid(
    List<CoverItem> items,
    PlEditConfig colors, {
    String id,
    double tileWidth,
  });
  // widget-method: allowed (the layouts draw these through the host, which tests replace; see test/screens/fake_host.dart)
  Widget coverColumns(
    List<Widget?> all,
    PlEditConfig colors, {
    List<int>? flex,
    List<String>? labels,
  });
  // widget-method: allowed (the layouts draw these through the host, which tests replace; see test/screens/fake_host.dart)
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
  // widget-method: allowed (the layouts draw these through the host, which tests replace; see test/screens/fake_host.dart)
  Widget paged(
    PlEditConfig colors,
    List<Widget> pages,
    List<String> labels, {
    List<String?>? badges,
  });

  /// The heading of a panel that shows what is [picked], or [all].
  String pickedOr(Set<String> picked, String all);

  /// By phone, the artists and albums are a page beside the tracks: opens the
  /// tracks, or the next page.
  void showTracks();
  void nextBrowsePage();

  /// Drags the divider of the browser pane by [dx], within [widest].
  void dragBrowser(double dx, double widest);
}

/// The rows of the list of artists (shows), after the one for all of them.
List<BrowserRow> _artistRows(
  LayoutHost host,
  PaneKit kit,
  LibraryBrowserLocalizations l10n,
) {
  final everything = kit.rows.everything;
  final drillArtists = kit.drillArtists;
  final parseCollaborators =
      !kit.rows.video &&
      !kit.rows.isMovies &&
      !(kit.rows.source?.podcast ?? false) &&
      !(kit.rows.source?.audiobooks ?? false) &&
      host.view.settings.parseCollaborators;
  final splitAmpersands =
      parseCollaborators && host.view.settings.splitAmpersands;
  final covers = kit.covers;
  return [
    BrowserRow(
      l10n.mlAllArtists,
      0,
      host.picks.artists.isEmpty,
      () {
        host.picks.pickAll();
        host.showTracks();
      },
    ),
    for (final name in drillArtists)
      BrowserRow(
        name,
        0,
        host.picks.artists.contains(name),
        pick: (kind: PickKind.artists, name: name),
        () {
          host.picks.pickArtist(name, drillArtists);
          host.nextBrowsePage();
        },
        leading: covers == null || !covers.artistPanel
            ? null
            : PaneCover.artist(covers, name),
        onSecondaryTap: () {
          if (!host.picks.artists.contains(name)) {
            host.picks.pickArtist(
              name,
              drillArtists,
            );
          }
          host.artworkMenu(
            kit.rows.video ? PanelKeys.shows : PanelKeys.musicArtists,
            [
              for (final t in everything)
                if (MediaLibrary.trackIsBy(
                  t,
                  name,
                  parseCollaborators: parseCollaborators,
                  splitAmpersands: splitAmpersands,
                ))
                  t.path,
            ],
          );
        },
      ),
  ];
}

/// The rows of the list of albums (seasons), after the one for all of them.
List<BrowserRow> _albumRows(
  LayoutHost host,
  PaneKit kit,
  LibraryBrowserLocalizations l10n,
) {
  final everything = kit.rows.everything;
  final drillAlbums = kit.drillAlbums;
  final parseCollaborators =
      !kit.rows.video &&
      !kit.rows.isMovies &&
      !(kit.rows.source?.podcast ?? false) &&
      !(kit.rows.source?.audiobooks ?? false) &&
      host.view.settings.parseCollaborators;
  final splitAmpersands =
      parseCollaborators && host.view.settings.splitAmpersands;
  final covers = kit.covers;
  return [
    BrowserRow(
      l10n.mlAllAlbums,
      0,
      host.picks.albums.isEmpty,
      () {
        host.picks.pickNoAlbums();
        host.showTracks();
      },
    ),
    for (final title in drillAlbums.toSet())
      BrowserRow(
        title,
        0,
        host.picks.albums.contains(title),
        pick: (kind: PickKind.albums, name: title),
        () {
          host.picks.pickAlbumOnly(
            title,
            drillAlbums,
          );
          host.nextBrowsePage();
        },
        leading: covers == null || !covers.albumPanel
            ? null
            : PaneCover.album(covers, title),
        onSecondaryTap: () {
          if (!host.picks.albums.contains(
            title,
          )) {
            host.picks.pickAlbumOnly(
              title,
              drillAlbums,
            );
          }
          host.artworkMenu(
            kit.rows.video ? PanelKeys.seasons : PanelKeys.musicAlbums,
            [
              for (final t in everything)
                if (t.album == title &&
                    (host.picks.artists.isEmpty ||
                        host.picks.artists.any(
                          (artist) => MediaLibrary.trackIsBy(
                            t,
                            artist,
                            parseCollaborators: parseCollaborators,
                            splitAmpersands: splitAmpersands,
                          ),
                        )))
                  t.path,
            ],
          );
        },
      ),
  ];
}

/// The drill-down: artists, then albums, then tracks.
class DrillLayout extends StatelessWidget {
  const DrillLayout({super.key, required this.host, required this.kit});

  final LayoutHost host;
  final PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final video = kit.rows.video;
    final artistKey = video ? PanelKeys.shows : PanelKeys.musicArtists;
    final albumKey = video ? PanelKeys.seasons : PanelKeys.musicAlbums;
    return host.coverColumns(
      [
        PanelSpace(
          panel: artistKey,
          onMenu: host.spaceMenu(artistKey),
          touch: host.view.touch,
          child: kit.drillPane("artists", _artistRows(host, kit, l10n)),
        ),
        if (kit.drillHasAlbums)
          PanelSpace(
            panel: albumKey,
            onMenu: host.spaceMenu(albumKey),
            touch: host.view.touch,
            child: kit.drillPane("albums", _albumRows(host, kit, l10n)),
          ),
        kit.content,
      ],
      host.colors,
      flex: const [2, 2, 3],
      labels: kit.pagedLabels(
        host.pickedOr(host.picks.artists, l10n.mlAllArtists),
        host.pickedOr(host.picks.albums, l10n.mlAllAlbums),
        host.localizations.mlTrackCount(kit.rows.tracks.length),
      ),
    );
  }
}

/// One list of artists and albums beside the tracks.
class BrowserLayout extends StatelessWidget {
  const BrowserLayout({super.key, required this.host, required this.kit});

  final LayoutHost host;
  final PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final colors = host.colors;
    final tracks = kit.rows.tracks;
    final constraints = kit.constraints;
    final widest = kit.widest;
    final browserWidth = kit.browserWidth;
    final content = kit.content;
    final browserPane = kit.browserPane;
    return host.sourcesOnTop && constraints.maxWidth < pagedBelow
        ? host.paged(
            colors,
            [browserPane, content],
            [
              host.pickedOr(
                {
                  ...host.picks.artists,
                  ...host.picks.albums,
                },
                l10n.mlAllArtists,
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
              PaneDivider(
                color: colors.normal,
                onDrag: (dx) => host.dragBrowser(dx, widest),
              ),
              Expanded(child: content),
            ],
          );
  }
}

/// Panels of the library's groups above the tracks.
class SplitLayout extends StatelessWidget {
  const SplitLayout({super.key, required this.host, required this.kit});

  final LayoutHost host;
  final PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final colors = host.colors;
    final isMovies = kit.rows.isMovies;
    final content = kit.content;
    final splitPanels = kit.splitPanels;
    return SplitPanels(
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
class MovieCoversLayout extends StatelessWidget {
  const MovieCoversLayout({super.key, required this.host, required this.kit});

  final LayoutHost host;
  final PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final colors = host.colors;
    final tracks = kit.rows.tracks;
    final paths = kit.rows.paths;
    final splitPanels = kit.splitPanels;
    return SplitPanels(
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
      bottom: PanelSpace(
        panel: PanelKeys.movies,
        onMenu: host.spaceMenu(PanelKeys.movies, grid: true),
        touch: host.view.touch,
        child: host.view.settings.hiddenArtwork.contains(PanelKeys.movies)
            ? kit.content
            : host.coverGrid(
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
      ),
    );
  }
}

/// Covers of shows, seasons and episodes.
class ShowCoversLayout extends StatelessWidget {
  const ShowCoversLayout({super.key, required this.host, required this.kit});

  final LayoutHost host;
  final PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final colors = host.colors;
    final hidden = host.view.settings.hiddenArtwork;
    final size = host.coverSize("shows", 92);
    // A panel whose artwork is hidden is its list again.
    final shows = hidden.contains(PanelKeys.shows)
        ? kit.drillPane("artists", _artistRows(host, kit, l10n))
        : host.coverGrid(
            host.artistTiles(kit.rows.everything, shows: true),
            colors,
            id: "showCovers",
            tileWidth: size,
          );
    final seasons = hidden.contains(PanelKeys.seasons)
        ? (kit.drillHasAlbums
              ? kit.drillPane("albums", _albumRows(host, kit, l10n))
              : null)
        : host.albumGrid(
            colors,
            all: kit.rows.everything,
            shows: true,
            id: "seasonCovers",
            size: size,
          );
    return host.coverColumns(
      [
        PanelSpace(
          panel: PanelKeys.shows,
          onMenu: host.spaceMenu(PanelKeys.shows, grid: true),
          touch: host.view.touch,
          child: shows,
        ),
        if (seasons != null)
          PanelSpace(
            panel: PanelKeys.seasons,
            onMenu: host.spaceMenu(PanelKeys.seasons, grid: true),
            touch: host.view.touch,
            child: seasons,
          ),
        PanelSpace(
          panel: PanelKeys.episodes,
          onMenu: host.spaceMenu(PanelKeys.episodes, grid: true),
          touch: host.view.touch,
          child: hidden.contains(PanelKeys.episodes)
              ? kit.content
              : host.coverGrid(
                  host.episodeTiles(kit.rows.tracks, kit.rows.paths),
                  colors,
                  id: "episodeCovers",
                  tileWidth: size,
                ),
        ),
      ],
      colors,
      labels: kit.pagedLabels(
        host.pickedOr(host.picks.artists, l10n.mlColumnShow),
        host.pickedOr(host.picks.albums, l10n.mlColumnSeasons),
        l10n.mlColumnEpisodes,
      ),
    );
  }
}

/// Covers of artists and albums beside the tracks.
class MusicCoversLayout extends StatelessWidget {
  const MusicCoversLayout({super.key, required this.host, required this.kit});

  final LayoutHost host;
  final PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final colors = host.colors;
    final hidden = host.view.settings.hiddenArtwork;
    final size = host.coverSize("music", 92);
    // A panel whose artwork is hidden is its list again.
    final artists = hidden.contains(PanelKeys.musicArtists)
        ? kit.drillPane("artists", _artistRows(host, kit, l10n))
        : host.coverGrid(
            host.artistTiles(kit.rows.everything, shows: false),
            colors,
            id: "artistCovers",
            tileWidth: size,
          );
    final albums = hidden.contains(PanelKeys.musicAlbums)
        ? (kit.drillHasAlbums
              ? kit.drillPane("albums", _albumRows(host, kit, l10n))
              : null)
        : host.albumGrid(
            colors,
            all: kit.rows.everything,
            shows: false,
            id: "albumCovers",
            size: size,
          );
    return host.coverColumns(
      [
        PanelSpace(
          panel: PanelKeys.musicArtists,
          onMenu: host.spaceMenu(PanelKeys.musicArtists, grid: true),
          touch: host.view.touch,
          child: artists,
        ),
        if (albums != null)
          PanelSpace(
            panel: PanelKeys.musicAlbums,
            onMenu: host.spaceMenu(PanelKeys.musicAlbums, grid: true),
            touch: host.view.touch,
            child: albums,
          ),
        kit.content,
      ],
      colors,
      flex: const [2, 2, 3],
      labels: kit.pagedLabels(
        host.pickedOr(host.picks.artists, l10n.mlAllArtists),
        host.pickedOr(host.picks.albums, l10n.mlAllAlbums),
        host.localizations.mlTrackCount(kit.rows.tracks.length),
      ),
    );
  }
}
