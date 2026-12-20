import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";
import "package:window_dock/window_dock.dart";

import "../generated/library_browser_localizations.dart";
import "../widgets/cover_grid.dart";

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

  /// Shows only the videos of [filter].
  void setVideoFilter(VideoFilter filter);

  /// Lays music, movies or shows out as [layout].
  void setLayout(MusicLayout layout);

  Picks get picks;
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

/// The drill-down: artists, then albums, then tracks.
class DrillLayout extends StatelessWidget {
  const DrillLayout({super.key, required this.host, required this.kit});

  final LayoutHost host;
  final PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final drillPane = kit.drillPane;
    final colors = host.colors;
    final everything = kit.rows.everything;
    final tracks = kit.rows.tracks;
    final content = kit.content;
    final pagedLabels = kit.pagedLabels;
    final drillArtists = kit.drillArtists;
    final drillAlbums = kit.drillAlbums;
    final drillHasAlbums = kit.drillHasAlbums;
    final parseCollaborators =
        !kit.rows.video &&
        !kit.rows.isMovies &&
        !(kit.rows.source?.podcast ?? false) &&
        !(kit.rows.source?.audiobooks ?? false) &&
        host.view.settings.parseCollaborators;
    final splitAmpersands =
        parseCollaborators && host.view.settings.splitAmpersands;
    final covers = kit.covers;
    return host.coverColumns(
      [
        drillPane("artists", [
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
                host.onContextMenu([
                  for (final t in everything)
                    if (MediaLibrary.trackIsBy(
                      t,
                      name,
                      parseCollaborators: parseCollaborators,
                      splitAmpersands: splitAmpersands,
                    ))
                      t.path,
                ]);
              },
            ),
        ]),
        if (drillHasAlbums)
          drillPane("albums", [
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
                  host.onContextMenu([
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
          l10n.mlAllArtists,
        ),
        host.pickedOr(
          host.picks.albums,
          l10n.mlAllAlbums,
        ),
        host.localizations.mlTrackCount(
          tracks.length,
        ),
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
class ShowCoversLayout extends StatelessWidget {
  const ShowCoversLayout({super.key, required this.host, required this.kit});

  final LayoutHost host;
  final PaneKit kit;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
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
          l10n.mlColumnShow,
        ),
        host.pickedOr(
          host.picks.albums,
          l10n.mlColumnSeasons,
        ),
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
          l10n.mlAllArtists,
        ),
        host.pickedOr(
          host.picks.albums,
          l10n.mlAllAlbums,
        ),
        host.localizations.mlTrackCount(
          tracks.length,
        ),
      ),
    );
  }
}
