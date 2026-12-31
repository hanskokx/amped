import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;
import "package:window_dock/window_dock.dart";

import "../classes/library_view_settings.dart";
import "../generated/library_browser_localizations.dart";
import "../widgets/cover_grid.dart";
import "../widgets/empty_note.dart";
import "../widgets/empty_space_menu.dart";
import "library_view.dart";
import "library_view_browser.dart";
import "library_view_chrome.dart";
import "library_view_columns.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_layouts.dart";
import "library_view_podcast.dart";
import "library_view_split.dart";
import "library_view_toolbar.dart";
import "library_view_touch.dart";
import "library_view_tracks.dart";

/// What the music, movie and show views work out from the library and what
/// the user picked, before they draw anything.
class MusicRows {
  const MusicRows({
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
    this.plain = false,
  });

  final MediaLibrary library;
  final LibrarySource? source;
  final MusicLayout layout;
  final bool isMovies;
  final bool video;

  /// Video files not known as movies or episodes: they are listed as movies
  /// are, but only as a table of titles and lengths.
  final bool plain;
  final List<TrackTags> tracks;
  final List<String> paths;
  final List<String> target;
  final Widget scanStatus;
  final DateTime? Function(TrackTags track) dateOf;
  final List<TrackTags> everything;
  final Map<String, DateTime?> dates;

  /// Whether the movies or episodes are a grid of covers in place of the
  /// table: in every layout but the covers one where the settings say so, and
  /// always in the covers-only layout.
  bool tracksGrid(LibraryViewSettings settings) =>
      (isMovies || video) &&
      layout != MusicLayout.covers &&
      !library.isEmpty &&
      (layout == MusicLayout.coversOnly ||
          settings.lookOf(isMovies ? PanelKeys.movies : PanelKeys.episodes) ==
              PanelLook.covers);

  /// Whether anything in the view is a grid of covers, whose size the user
  /// can choose.
  bool showsCovers(LibraryViewSettings settings) {
    if (library.isEmpty) return false;
    bool covers(String key) => settings.lookOf(key) == PanelLook.covers;
    return layout == MusicLayout.covers ||
        tracksGrid(settings) ||
        layout == MusicLayout.split &&
            !isMovies &&
            (covers(video ? PanelKeys.shows : PanelKeys.musicArtists) ||
                covers(video ? PanelKeys.seasons : PanelKeys.musicAlbums));
  }

  /// Works out what the views show from the library and what is picked, and
  /// keeps the picks to what is there.
  factory MusicRows.of(
    LayoutHost host,
    LibrarySource? source,
    MediaLibrary browsed,
  ) {
    final view = host.view;
    final library = browsed;
    // Movies are a plain list; the rest, as chosen.
    final video = source?.shows ?? false;
    // Shows have no albums to drill through: their list.
    final plain = source?.plainVideos ?? false;
    final layout = plain
        ? MusicLayout.tracks
        : (source?.movies ?? false)
        ? host.viewSettings.movieLayout
        : video && host.viewSettings.musicLayout == MusicLayout.drill
        ? MusicLayout.browser
        : host.viewSettings.musicLayout;
    final isMovies = plain || (source?.movies ?? false);
    final articles = sortArticlesOf(
      view.localizations,
      ignore: view.settings.ignoreArticles,
    );
    library.sortArticles = articles;
    final parseCollaborators =
        !video &&
        !isMovies &&
        !(source?.podcast ?? false) &&
        !(source?.audiobooks ?? false) &&
        view.settings.parseCollaborators;
    final splitAmpersands = parseCollaborators && view.settings.splitAmpersands;
    final hideGuestArtists =
        parseCollaborators && view.settings.hideGuestArtists;
    // Tags edited since may have renamed what is picked away: back
    // to everything, rather than an empty list.
    final known = library
        .artistsFor(
          parseCollaborators: parseCollaborators,
          splitAmpersands: splitAmpersands,
          hideGuestOnly: hideGuestArtists,
        )
        .toSet();
    if (!host.namesUnsettled && !known.containsAll(host.picks.artists)) {
      host.picks.artists = host.picks.artists.intersection(known);
      host.picks.selected = {};
    }
    final albumsHere = <String>{
      for (final artist
          in host.picks.artists.isEmpty
              ? <String?>[null]
              : host.picks.artists.toList())
        ...library.albums(
          artist: artist,
          parseCollaborators: parseCollaborators,
          splitAmpersands: splitAmpersands,
        ),
    };
    if (!albumsHere.containsAll(host.picks.albums)) {
      host.picks.albums = host.picks.albums.intersection(albumsHere);
      host.picks.selected = {};
    }
    final everything = isMovies || video
        ? filterVideos(
            [
              for (final t in library.search(
                query: host.query.text,
                parseCollaborators: parseCollaborators,
                splitAmpersands: splitAmpersands,
              ))
                if (!host.viewSettings.hideWatched || (t.progress ?? 0) < 1) t,
            ],
            host.viewSettings.videoFilter,
            shows: video,
          )
        : library.search(
            query: host.query.text,
            parseCollaborators: parseCollaborators,
            splitAmpersands: splitAmpersands,
          );
    final inLists = {
      for (final name in host.picks.lists) ...?source?.lists[name],
    };
    final unsorted = [
      for (final track in everything)
        if ((host.picks.artists.isEmpty ||
                host.picks.artists.any(
                  (artist) => MediaLibrary.trackIsBy(
                    track,
                    artist,
                    parseCollaborators: parseCollaborators,
                    splitAmpersands: splitAmpersands,
                  ),
                )) &&
            (host.picks.albums.isEmpty ||
                host.picks.albums.contains(track.album)) &&
            (!isMovies ||
                ((host.picks.categories.isEmpty ||
                        track.genres.any(
                          host.picks.categories.contains,
                        )) &&
                    (host.picks.lists.isEmpty ||
                        inLists.contains(track.path)))))
          track,
    ];
    // Sorted as the headings say, else as the library has them.
    final sortedBy = host.viewSettings.musicSortColumn;
    final byDate =
        (isMovies || video) && host.viewSettings.videoSort != VideoSort.name;
    final sortedTracks = sortedBy == null
        ? unsorted
        : LibraryColumn.sorted(
            unsorted,
            sortedBy,
            host.viewSettings.musicSortAscending,
            ratingOf: host.ratingOf,
            articles: articles,
          );
    // Movies the most recent first when asked; a
    // show's episodes stay in their order, the shows
    // follow the date of their latest episode.
    final dates = video
        ? datesOfShows(unsorted, host.viewSettings.videoSort)
        : const <String, DateTime?>{};
    DateTime? dateOf(TrackTags t) =>
        video ? dates[t.artist] : videoDate(t, host.viewSettings.videoSort);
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
    final Widget scanStatus;
    if (host.cancelPrompt != null) {
      // The question lives in the feature's own strings, and this factory
      // has no context: the feature's receiver is found by name.
      final l10n = lookupLibraryBrowserLocalizations(
        Locale(view.localizations.localeName.split("_").first),
      );
      scanStatus = Text(
        l10n.mlCancelPrompt,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );
    } else {
      scanStatus = ScanningText(count: library.scanned);
    }
    final paths = [for (final t in tracks) t.path];
    host.navPaths = paths;
    // Selected tracks that a new search hid are not selected.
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
    return MusicRows(
      library: library,
      source: source,
      layout: layout,
      isMovies: isMovies,
      video: video,
      plain: plain,
      tracks: tracks,
      paths: paths,
      target: target,
      scanStatus: scanStatus,
      dateOf: dateOf,
      everything: everything,
      dates: dates,
    );
  }
}

/// The pictures before the rows of the artists and albums panes: an artist's
/// image (from the URL its tracks carry) and an album's cover (from its first
/// track); for shows, a show's and a season's poster.
class PaneCovers {
  const PaneCovers._(
    this._host,
    this._artists,
    this._albums, {
    required this.artistPanel,
    required this.albumPanel,
    required this.shows,
  });

  final LayoutHost _host;
  final Map<String, TrackTags> _artists;
  final Map<String, TrackTags> _albums;

  /// Whether the rows of the artists (shows) panel, and of the albums
  /// (seasons) panel, have a picture before them.
  final bool artistPanel;
  final bool albumPanel;

  /// Whether the panels list shows and seasons, not artists and albums.
  final bool shows;

  /// The pictures for [rows], or null where no panel shows them: not for
  /// movies, and for the panels the settings leave as plain lists.
  static PaneCovers? of(LayoutHost host, MusicRows rows) {
    final view = host.view;
    if (rows.isMovies) return null;
    final video = rows.video;
    final artistPanel =
        view.settings.lookOf(
          video ? PanelKeys.shows : PanelKeys.musicArtists,
        ) !=
        PanelLook.list;
    final albumPanel =
        view.settings.lookOf(
          video ? PanelKeys.seasons : PanelKeys.musicAlbums,
        ) !=
        PanelLook.list;
    if (!artistPanel && !albumPanel) return null;
    final artists = <String, TrackTags>{};
    final albums = <String, TrackTags>{};
    for (final track in rows.everything) {
      if (track.artist case final artist?) {
        final known = artists[artist];
        final has = video
            ? (TrackTags t) => t.showImageUrl != null
            : (TrackTags t) => t.artistImageUrl != null;
        if (known == null || (!has(known) && has(track))) {
          artists[artist] = track;
        }
      }
      if (track.album case final album?) albums.putIfAbsent(album, () => track);
    }
    return PaneCovers._(
      host,
      artists,
      albums,
      artistPanel: artistPanel,
      albumPanel: albumPanel,
      shows: video,
    );
  }

  /// How the image of the artist or show [name] is loaded, or null with
  /// none.
  Future<ImageProvider?> Function()? _artistLoader(String name) {
    final track = _artists[name];
    final url = shows ? track?.showImageUrl : track?.artistImageUrl;
    final view = _host.view;
    return url == null ? null : () async => view.coverProvider(url);
  }

  /// How the cover of the album or season [title] is loaded, or null with
  /// none.
  Future<ImageProvider?> Function()? _albumLoader(String title) {
    final track = _albums[title];
    final view = _host.view;
    if (shows) {
      final url = track?.seasonImageUrl;
      return url == null ? null : () async => view.coverProvider(url);
    }
    final loader = view.coverLoader;
    return track == null || loader == null
        ? null
        : () async {
            final bytes = await loader(track.path);
            return bytes == null ? null : MemoryImage(bytes);
          };
  }
}

/// A list of a drill-down or browser layout, with its rows registered for
/// the arrow keys.
class DrillPane extends StatelessWidget {
  const DrillPane({
    super.key,
    required this.host,
    required this.id,
    required this.rows,
    required this.skin,
    required this.colors,
  });

  final LayoutHost host;
  final String id;
  final List<BrowserRow> rows;
  final ClassicSkinData? skin;
  final PlEditConfig colors;

  @override
  Widget build(BuildContext context) {
    host.panels.items[id] = [for (final row in rows) row.text];
    host.panels.rows[id] = [
      for (final row in rows)
        (
          selected: row.selected,
          pick: row.onTap,
        ),
    ];
    return PaneFocus(
      key: host.panels.keyOf(id),
      id: id,
      focus: host.panels.focus,
      onFocus: host.panels.focusOn,
      colors: colors,
      child: SkinList(
        skin: skin,
        colors: colors,
        controller: host.panels.scrollOf(id),
        itemCount: rows.length,
        picks: [for (final row in rows) row.pick],
        itemBuilder: (context, i) => BrowserItem(
          row: rows[i],
          colors: colors,
        ),
      ),
    );
  }
}

/// A picture before a row of a pane, as tall as the row leaves room for.
class PaneCover extends StatelessWidget {
  const PaneCover({
    required this.colors,
    required this.icon,
    required this.load,
    super.key,
  });

  /// The image of the artist [name].
  PaneCover.artist(PaneCovers covers, String name)
    : this(
        key: ValueKey("pane-cover:artist:$name"),
        colors: covers._host.view.colors,
        icon: covers.shows ? Icons.tv : Icons.person,
        load: covers._artistLoader(name),
      );

  /// The cover of the album [title].
  PaneCover.album(PaneCovers covers, String title)
    : this(
        key: ValueKey("pane-cover:album:$title"),
        colors: covers._host.view.colors,
        icon: covers.shows ? Icons.video_library_outlined : Icons.album,
        load: covers._albumLoader(title),
      );

  final PlEditConfig colors;
  final IconData icon;
  final Future<ImageProvider?> Function()? load;

  @override
  Widget build(BuildContext context) => RowCover(
    colors: colors,
    icon: icon,
    load: load,
    size: rowHeightOf(context) - (Touch.of(context) ? 8 : 4),
  );
}

/// What the layouts of the music, movie and show panes are made of: the
/// room they have, the tracks pane and the lists the drill-down and the browser
/// show.
class PaneKit {
  const PaneKit({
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
    this.covers,
  });

  /// The pictures before the rows of the artists and albums, or null for
  /// none.
  final PaneCovers? covers;

  final MusicRows rows;
  final BoxConstraints constraints;

  /// The widest the browser pane can be made.
  final double widest;
  final double browserWidth;

  /// The tracks.
  final Widget content;
  final List<PanelSpec>? splitPanels;

  /// The headings of the panes when they are shown a page at a time, or none.
  final List<String>? Function(String a, String b, String c) pagedLabels;
  final Widget browserPane;

  /// A list pane of the drill-down.
  final Widget Function(String id, List<BrowserRow> rows) drillPane;
  final List<String> drillArtists;
  final List<String> drillAlbums;
  final bool drillHasAlbums;
}

/// What the Media Library shows for music, movies and shows.
class MusicBody extends StatelessWidget {
  const MusicBody({
    super.key,
    required this.host,
    required this.source,
    required this.browsed,
    required this.outer,
    required this.compact,
  });

  final LayoutHost host;
  final LibrarySource? source;
  final MediaLibrary browsed;
  final BoxConstraints outer;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: browsed,
      builder: (context, _) {
        final rows = MusicRows.of(host, source, browsed);
        if (compact) return CompactMusic(host: host, rows: rows);
        return Column(
          children: [
            MusicSearchRow(host: host, rows: rows, outer: outer),
            MusicPanes(host: host, rows: rows),
            MusicStatusRow(host: host, rows: rows),
          ],
        );
      },
    );
  }
}

/// The phone's view of music: a list of tracks, a search field and a menu.
class CompactMusic extends StatelessWidget {
  const CompactMusic({super.key, required this.host, required this.rows});

  final LayoutHost host;
  final MusicRows rows;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final view = host.view;
    final colors = view.colors;
    final library = rows.library;
    final source = rows.source;
    final isMovies = rows.isMovies;
    final video = rows.video;
    final tracks = rows.tracks;
    final paths = rows.paths;
    final l = view.localizations;
    String? musicLabel(LibraryColumn c) => switch (c) {
      LibraryColumn.artist => l10n.mlColumnArtist,
      LibraryColumn.album => l10n.mlColumnAlbum,
      LibraryColumn.number => l10n.mlColumnNumber,
      LibraryColumn.title => l10n.mlColumnTitle,
      LibraryColumn.length => l.mlColumnLength,
      LibraryColumn.genre => l10n.mlColumnGenre,
      LibraryColumn.rating => l10n.mlColumnRating,
      _ => null,
    };
    host.panels.names = const ["tracks"];
    host.panels.rows = {};
    host.panels.focus = "tracks";
    final entries = isMovies || video
        ? <MenuEntry>[
            for (final sort in VideoSort.values)
              MenuEntry(
                label: videoSortLabel(l10n, sort),
                active: host.viewSettings.videoSort == sort,
                onTap: () => host.viewSettings.setVideoSort(sort),
              ),
            const MenuEntry(
              label: "",
              active: false,
            ),
            for (final filter in VideoFilter.values)
              MenuEntry(
                label: videoFilterLabel(l10n, filter, shows: video),
                active: host.viewSettings.videoFilter == filter,
                onTap: () => host.setVideoFilter(filter),
              ),
            const MenuEntry(
              label: "",
              active: false,
            ),
            MenuEntry(
              label: l10n.mlHideWatched,
              active: host.viewSettings.hideWatched,
              onTap: () => host.setHideWatched(!host.viewSettings.hideWatched),
            ),
          ]
        : <MenuEntry>[
            for (final column in LibraryColumn.music)
              if (musicLabel(column) case final name?)
                MenuEntry(
                  label: name,
                  active: host.viewSettings.musicSortColumn == column,
                  // The arrow says which way the
                  // column is sorted; choosing it
                  // again reverses it.
                  ascending: host.viewSettings.musicSortAscending,
                  onTap: () => host.viewSettings.sortMusicBy(column),
                ),
          ];
    return Column(
      children: [
        CompactBar(
          controller: host.query,
          focusNode: host.queryFocus,
          colors: colors,
          entries: entries,
        ),
        Expanded(
          child: library.isEmpty
              ? EmptyNote(
                  library.scanning ? l.mlTrackCount(0) : host.emptyText(source),
                )
              : TrackList(
                  controller: host.compactScroll,
                  skin: view.skin,
                  tracks: tracks,
                  colors: colors,
                  selected: host.picks.selected,
                  onSelect: (path) => host.picks.selectTrack(path, paths),
                  onPlay: (path) => view.onPlay([path]),
                  onContextMenu: (path) => host.trackMenu(path, paths),
                ),
        ),
      ],
    );
  }
}

/// The search field and the buttons beside it.
class MusicSearchRow extends StatelessWidget {
  const MusicSearchRow({
    super.key,
    required this.host,
    required this.rows,
    required this.outer,
  });

  final LayoutHost host;
  final MusicRows rows;
  final BoxConstraints outer;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final view = host.view;
    final colors = view.colors;
    final layout = rows.layout;
    final isMovies = rows.isMovies;
    final video = rows.video;
    return SearchRow(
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
              isMovies
                  ? host.viewSettings.movieColumns
                  : video
                  ? host.viewSettings.showColumns
                  : host.viewSettings.musicColumns,
              host.viewSettings.musicSortColumn,
              host.viewSettings.musicSortAscending,
              host.viewSettings.sortMusicBy,
              music: true,
              arrow: false,
            ),
      videoSortChoices: isMovies || video
          ? [
              for (final sort in VideoSort.values)
                NativeMenuItem(
                  label: videoSortLabel(l10n, sort),
                  checked: host.viewSettings.videoSort == sort,
                  onSelected: () => host.viewSettings.setVideoSort(sort),
                ),
            ]
          : const [],
      sortAscending: host.viewSettings.musicSortAscending,
      onFlipSort: () => host.update(() {
        host.viewSettings.musicSortAscending =
            !host.viewSettings.musicSortAscending;
        host.viewSettings.remember();
      }),
      filterChoices: isMovies || video
          ? [
              for (final filter in VideoFilter.values)
                NativeMenuItem(
                  label: videoFilterLabel(l10n, filter, shows: video),
                  checked: host.viewSettings.videoFilter == filter,
                  onSelected: () => host.setVideoFilter(filter),
                ),
            ]
          : const [],
      toggles: isMovies || video
          ? [
              ViewToggle(
                label: l10n.mlHideWatched,
                value: host.viewSettings.hideWatched,
                onChanged: host.setHideWatched,
              ),
              ViewToggle(
                label: l10n.mlVideoThumbnails,
                value: host.viewSettings.videoThumbnails,
                onChanged: host.setVideoThumbnails,
              ),
            ]
          : const [],
      tools: host.tools(
        host.sortButton(
          isMovies
              ? host.viewSettings.movieColumns
              : video
              ? host.viewSettings.showColumns
              : host.viewSettings.musicColumns,
          host.viewSettings.musicSortColumn,
          host.viewSettings.musicSortAscending,
          host.viewSettings.sortMusicBy,
          music: true,
        ),
      ),
      trailing: isMovies || video
          ? VideoControls(
              colors: colors,
              sort: host.viewSettings.videoSort,
              filter: host.viewSettings.videoFilter,
              shows: video,
              hide: host.viewSettings.hideWatched,
              hideLabel: l10n.mlHideWatched,
              hideTip: l10n.mlHideWatchedTip,
              onHide: host.setHideWatched,
              onSort: host.viewSettings.setVideoSort,
              onFilter: host.setVideoFilter,
              onShowChoices: view.onShowChoices,
            )
          : view.searchTrailing?.call(context, rows.source),
      // Plain videos have only their table to show.
      leading: rows.plain
          ? null
          : LayoutButtons(
              colors: colors,
              localizations: view.localizations,
              layout: layout,
              layouts: isMovies
                  ? const [
                      MusicLayout.tracks,
                      MusicLayout.split,
                      MusicLayout.covers,
                      MusicLayout.coversOnly,
                    ]
                  : video
                  ? const [
                      MusicLayout.tracks,
                      MusicLayout.browser,
                      MusicLayout.split,
                      MusicLayout.covers,
                    ]
                  : const [
                      MusicLayout.drill,
                      MusicLayout.browser,
                      MusicLayout.split,
                      MusicLayout.tracks,
                      MusicLayout.covers,
                    ],
              kind: isMovies
                  ? LayoutKind.movies
                  : video
                  ? LayoutKind.shows
                  : LayoutKind.music,
              coverSize: host.coverSize(
                isMovies
                    ? "movies"
                    : video
                    ? "shows"
                    : "music",
                isMovies ? CoverGrid.defaultTileWidth : 92,
              ),
              onCoverSize: rows.showsCovers(view.settings)
                  ? (size) => host.viewSettings.setCoverSize(
                      isMovies
                          ? "movies"
                          : video
                          ? "shows"
                          : "music",
                      size,
                    )
                  : null,
              onLayout: host.setLayout,
            ),
    );
  }
}

/// The tracks, as a table.
class MusicTrackTable extends StatelessWidget {
  const MusicTrackTable({super.key, required this.host, required this.rows});

  final LayoutHost host;
  final MusicRows rows;

  @override
  Widget build(BuildContext context) {
    final view = host.view;
    final colors = view.colors;
    final video = rows.video;
    final loader = view.coverLoader;
    final library = rows.library;
    final source = rows.source;
    final isMovies = rows.isMovies;
    final tracks = rows.tracks;
    final paths = rows.paths;
    // The panel whose pictures the table draws; none for plain videos.
    final spaceKey = rows.plain
        ? null
        : isMovies
        ? PanelKeys.movies
        : video
        ? PanelKeys.episodes
        : PanelKeys.musicTracks;
    final table = library.isEmpty
        // The progress is in the status row.
        ? EmptyNote(
            library.scanning
                ? view.localizations.mlTrackCount(0)
                : host.emptyText(source),
          )
        : TrackTable(
            key: host.musicTable,
            music: true,
            skin: view.skin,
            colors: colors,
            localizations: view.localizations,
            tracks: tracks,
            selected: host.picks.selected,
            onSelect: (path) => host.picks.selectTrack(path, paths),
            onPlay: (path) => view.onPlay([path]),
            // Music's tracks toggle the artwork of their kind, as anywhere.
            onContextMenu: (path) => host.trackMenu(
              path,
              paths,
              spaceKey == null || spaceKey == PanelKeys.musicTracks
                  ? null
                  : (picked) => host.artworkMenu(spaceKey, picked),
            ),
            sortColumn: host.viewSettings.musicSortColumn,
            sortAscending: host.viewSettings.musicSortAscending,
            onSort: host.viewSettings.sortMusicBy,
            columns: rows.plain
                ? [
                    for (final c in host.viewSettings.movieColumns)
                      if (c == LibraryColumn.title || c == LibraryColumn.length)
                        c,
                  ]
                : isMovies
                ? host.viewSettings.movieColumns
                : video
                ? [
                    // One show or season
                    // needs no column
                    // to say which.
                    for (final c in host.viewSettings.showColumns)
                      if (!(c == LibraryColumn.showName &&
                              host.picks.artists.length == 1) &&
                          !(c == LibraryColumn.season &&
                              host.picks.albums.length == 1))
                        c,
                  ]
                : host.viewSettings.musicColumns,
            widths: host.widths,
            onMoveColumn: (moved, target) => host.viewSettings.moveColumn(
              moved,
              target,
              music: true,
              movies: isMovies,
              shows: video,
            ),
            onResizeColumn: host.viewSettings.resizeColumn,
            onResetColumn: host.viewSettings.resetColumn,
          );
    // A picture before each row, where the settings ask for one.
    final Widget pictured;
    if ((isMovies || video) &&
        view.settings.lookOf(
              isMovies ? PanelKeys.movies : PanelKeys.episodes,
            ) ==
            PanelLook.listCovers) {
      pictured = RowCovers(
        cover: (track) => RowCover(
          key: ValueKey("row-cover:${track.path}"),
          colors: colors,
          icon: isMovies ? Icons.movie_outlined : Icons.tv,
          load: isMovies
              ? (loader == null
                    ? null
                    : () async {
                        final bytes = await loader(track.path);
                        return bytes == null ? null : MemoryImage(bytes);
                      })
              : track.imageUrl == null
              ? null
              : () async => view.coverProvider(track.imageUrl!),
        ),
        child: table,
      );
    } else {
      pictured =
          view.settings.albumArtwork && loader != null && !video && !isMovies
          ? RowCovers(
              cover: (track) => RowCover(
                key: ValueKey("row-cover:${track.path}"),
                colors: colors,
                icon: Icons.album,
                load: () async {
                  final bytes = await loader(track.path);
                  return bytes == null ? null : MemoryImage(bytes);
                },
              ),
              child: table,
            )
          : table;
    }
    return spaceKey == null
        ? pictured
        : PanelSpace(
            panel: spaceKey,
            onMenu: host.spaceMenu(spaceKey),
            touch: view.touch,
            child: pictured,
          );
  }
}

/// The status line and the buttons under the panes.
class MusicStatusRow extends StatelessWidget {
  const MusicStatusRow({super.key, required this.host, required this.rows});

  final LayoutHost host;
  final MusicRows rows;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final view = host.view;
    final colors = view.colors;
    final library = rows.library;
    final tracks = rows.tracks;
    final target = rows.target;
    final scanStatus = rows.scanStatus;
    return StatusRow(
      localizations: view.localizations,
      buttonBuilder: view.buttonBuilder,
      colors: colors,
      status: library.scanning
          ? scanStatus
          : Text(
              _status(tracks),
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
    );
  }

  /// "1 artist, 3 albums, 16 tracks": what is selected, or the number of
  /// tracks listed when nothing is.
  String _status(List<TrackTags> tracks) {
    // The counts live in the feature's own strings, apart from the shared
    // track counts; there is no context here, so the feature's receiver
    // is found by name from the app's.
    final l = host.view.localizations;
    final l10n = lookupLibraryBrowserLocalizations(
      Locale(l.localeName.split("_").first),
    );
    if (host.picks.artists.isEmpty &&
        host.picks.albums.isEmpty &&
        host.picks.selected.isEmpty) {
      return l.mlTrackCount(tracks.length);
    }
    return [
      if (host.picks.artists.isNotEmpty)
        l10n.mlArtistCount(host.picks.artists.length),
      if (host.picks.albums.isNotEmpty)
        l10n.mlAlbumCount(host.picks.albums.length),
      l.mlSelectedTrackCount(
        host.picks.selected.isEmpty
            ? tracks.length
            : host.picks.selected.length,
      ),
    ].join(", ");
  }
}

/// The panes of music, movies and shows, in the layout the user chose.
class MusicPanes extends StatelessWidget {
  const MusicPanes({super.key, required this.host, required this.rows});

  final LayoutHost host;
  final MusicRows rows;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final view = host.view;
    final colors = view.colors;
    final everything = rows.everything;
    final library = rows.library;
    final layout = rows.layout;
    final isMovies = rows.isMovies;
    final video = rows.video;
    final articles = sortArticlesOf(
      view.localizations,
      ignore: view.settings.ignoreArticles,
    );
    final parseCollaborators =
        !video &&
        !isMovies &&
        !(rows.source?.podcast ?? false) &&
        !(rows.source?.audiobooks ?? false) &&
        view.settings.parseCollaborators;
    final splitAmpersands = parseCollaborators && view.settings.splitAmpersands;
    return Expanded(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Neither side gets narrower than the artists
          // pane starts out.
          final widest = max(
            LibraryViewState.minPaneWidth,
            constraints.maxWidth -
                (view.touch ? touchDividerWidth : PaneDivider.width) -
                LibraryViewState.minPaneWidth,
          );
          final browserWidth = host.viewSettings.browserWidth.clamp(
            LibraryViewState.minPaneWidth,
            widest,
          );
          final tracksGrid = rows.tracksGrid(view.settings);
          final gridId = isMovies ? "movieCovers" : "episodeCovers";
          final Widget plainContent = MusicTrackTable(host: host, rows: rows);
          final Widget content = tracksGrid
              ? host.coverGrid(
                  isMovies
                      ? host.coverItems(
                          rows.tracks,
                          rows.paths,
                          books: false,
                          podcasts: false,
                          movies: true,
                          shows: false,
                        )
                      : host.episodeTiles(rows.tracks, rows.paths),
                  colors,
                  id: gridId,
                  tileWidth: host.coverSize(
                    isMovies ? "movies" : "shows",
                    isMovies ? CoverGrid.defaultTileWidth : 92,
                  ),
                )
              : PaneFocus(
                  id: "tracks",
                  focus: host.panels.focus,
                  onFocus: host.panels.focusOn,
                  colors: colors,
                  child: plainContent,
                );
          final covers = PaneCovers.of(host, rows);
          final splitPanels = _gridded(
            _splitPanels(rows, constraints, covers),
            rows,
            colors,
          );
          // The panels the arrow keys move between.
          // The drill-down's panels: the artists, the albums
          // of those picked (when there is more than one to
          // pick from) and the tracks.
          // The covers layout lists names too, in a panel whose artwork is
          // hidden.
          final hidden = view.settings.hiddenArtwork;
          final listsNames =
              layout == MusicLayout.drill ||
              layout == MusicLayout.covers && !isMovies && hidden.isNotEmpty;
          final drillArtists = listsNames
              ? library.artistsMatching(
                  host.query.text,
                  parseCollaborators: parseCollaborators,
                  splitAmpersands: splitAmpersands,
                  hideGuestOnly:
                      parseCollaborators && view.settings.hideGuestArtists,
                )
              : const <String>[];
          final drillAlbums = listsNames
              ? [
                  if (host.picks.artists.isEmpty)
                    ...library.albums(
                      query: host.query.text,
                      parseCollaborators: parseCollaborators,
                      splitAmpersands: splitAmpersands,
                    )
                  else
                    for (final name in drillArtists)
                      if (host.picks.artists.contains(name))
                        ...library.albums(
                          artist: name,
                          query: host.query.text,
                          parseCollaborators: parseCollaborators,
                          splitAmpersands: splitAmpersands,
                        ),
                ]
              : const <String>[];
          // By touch, one album is no page worth stopping at; with a mouse its
          // panel stays, so that the others do not jump.
          final drillHasAlbums =
              drillAlbums.toSet().length > (view.touch ? 1 : 0);
          final bottom = tracksGrid ? gridId : "tracks";
          host.panels.names = switch (layout) {
            MusicLayout.tracks || MusicLayout.coversOnly => [bottom],
            MusicLayout.drill => [
              "artists",
              if (drillHasAlbums) "albums",
              bottom,
            ],
            MusicLayout.browser => [
              "browser",
              bottom,
            ],
            MusicLayout.split =>
              isMovies
                  ? [
                      "categories",
                      "lists",
                      bottom,
                    ]
                  : [
                      "artists",
                      "albums",
                      bottom,
                    ],
            MusicLayout.covers =>
              isMovies
                  ? const [
                      "categories",
                      "lists",
                      "covers",
                    ]
                  : video
                  ? [
                      hidden.contains(PanelKeys.shows)
                          ? "artists"
                          : "showCovers",
                      hidden.contains(PanelKeys.seasons)
                          ? "albums"
                          : "seasonCovers",
                      hidden.contains(PanelKeys.episodes)
                          ? "tracks"
                          : "episodeCovers",
                    ]
                  : [
                      hidden.contains(PanelKeys.musicArtists)
                          ? "artists"
                          : "artistCovers",
                      hidden.contains(PanelKeys.musicAlbums)
                          ? "albums"
                          : "albumCovers",
                      "tracks",
                    ],
          };
          host.panels.items = {
            for (final panel in splitPanels ?? const <PanelSpec>[])
              panel.id: [for (final row in panel.rows) row.name],
          };
          host.panels.rows = {
            for (final panel in splitPanels ?? const <PanelSpec>[])
              panel.id: [
                for (final row in panel.rows)
                  (
                    selected: row.selected,
                    pick: row.onTap,
                  ),
              ],
          };
          if (!host.panels.names.contains(host.panels.focus)) {
            host.panels.focus = host.panels.names.contains(bottom)
                ? bottom
                : host.panels.names.last;
          }
          List<String>? pagedLabels(
            String a,
            String b,
            String c,
          ) => view.sourcesOnTop && constraints.maxWidth < pagedBelow
              ? [a, b, c]
              : null;
          final Widget browserPane = PaneFocus(
            key: host.panels.keyOf("browser"),
            id: "browser",
            focus: host.panels.focus,
            onFocus: host.panels.focusOn,
            colors: colors,
            child: BrowserList(
              display: nameDisplay(
                articles,
                atEnd: view.settings.articlesAtEnd,
              ),
              controller: host.panels.scrollOf(
                "browser",
              ),
              onRows: (rows) => host.panels.rows["browser"] = [
                for (final row in rows)
                  (
                    selected: row.selected,
                    pick: row.onTap,
                  ),
              ],
              skin: view.skin,
              colors: colors,
              allArtists: l10n.mlAllArtists,
              allAlbums: l10n.mlAllAlbums,
              library: library,
              query: host.query.text,
              parseCollaborators: parseCollaborators,
              splitAmpersands: splitAmpersands,
              hideGuestArtists:
                  parseCollaborators && view.settings.hideGuestArtists,
              artists: host.picks.artists,
              albums: host.picks.albums,
              onAll: () {
                host.picks.pickAll();
                host.showTracks();
              },
              onArtist: (name, names) {
                host.picks.pickArtist(name, names);
                host.showTracks();
              },
              onAlbum: (artist, title, titles) {
                host.picks.pickAlbum(artist, title, titles);
                host.showTracks();
              },
              onArtistMenu: (artist) => view.onContextMenu([
                for (final t in everything)
                  if (MediaLibrary.trackIsBy(
                    t,
                    artist,
                    parseCollaborators: parseCollaborators,
                    splitAmpersands: splitAmpersands,
                  ))
                    t.path,
              ]),
              onAlbumMenu:
                  (
                    artist,
                    album,
                  ) => view.onContextMenu(
                    [
                      for (final t in everything)
                        if (t.album == album &&
                            (artist == null ||
                                MediaLibrary.trackIsBy(
                                  t,
                                  artist,
                                  parseCollaborators: parseCollaborators,
                                  splitAmpersands: splitAmpersands,
                                )))
                          t.path,
                    ],
                  ),
            ),
          );
          final kit = PaneKit(
            rows: rows,
            constraints: constraints,
            widest: widest,
            browserWidth: browserWidth,
            content: content,
            splitPanels: splitPanels,
            pagedLabels: pagedLabels,
            browserPane: browserPane,
            drillPane: (id, rows) => DrillPane(
              host: host,
              id: id,
              rows: rows,
              skin: view.skin,
              colors: colors,
            ),
            drillArtists: drillArtists,
            drillAlbums: drillAlbums,
            drillHasAlbums: drillHasAlbums,
            covers: covers,
          );
          final Widget row = switch (layout) {
            MusicLayout.tracks || MusicLayout.coversOnly => content,
            MusicLayout.drill => DrillLayout(host: host, kit: kit),
            MusicLayout.covers when isMovies => MovieCoversLayout(
              host: host,
              kit: kit,
            ),
            MusicLayout.covers when video => ShowCoversLayout(
              host: host,
              kit: kit,
            ),
            MusicLayout.covers => MusicCoversLayout(host: host, kit: kit),
            MusicLayout.browser => BrowserLayout(host: host, kit: kit),
            MusicLayout.split => SplitLayout(host: host, kit: kit),
          };
          // [row] with the panel of details under it, when there is room.
          final details =
              library.isEmpty ||
                  (view.touch && constraints.maxHeight < touchDetailsBelow)
              ? null
              : _musicDetails(rows.tracks);
          if (details == null) return row;
          final pages = _selectedDetails(rows.tracks);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: row),
              DetailsPanel(
                key: ValueKey(details.cover?.key),
                details: details,
                pages: pages,
                page: pages.length - 1,
                onSeek: null,
                colors: colors,
                label: l10n.mlDetails,
                maxHeight: constraints.maxHeight / 2,
                totalMax: max(
                  0,
                  constraints.maxHeight * 0.6 - 21,
                ),
                collapsed: host.viewSettings.coverCollapsed,
                extra: host.viewSettings.detailsExtra,
                onGrow: host.viewSettings.growDetails,
                onOpenArtwork: view.onOpenArtwork == null
                    ? null
                    : (image) => view.onOpenArtwork!(
                        details.title,
                        image,
                      ),
                onToggle: host.viewSettings.toggleCover,
              ),
            ],
          );
        },
      ),
    );
  }

  /// [panels] with a grid of covers in place of the list of each the
  /// settings show as covers.
  List<PanelSpec>? _gridded(
    List<PanelSpec>? panels,
    MusicRows rows,
    PlEditConfig colors,
  ) {
    if (panels == null || rows.isMovies) return panels;
    final view = host.view;
    final video = rows.video;
    final kind = video ? "shows" : "music";
    final size = host.coverSize(kind, 92);
    bool covers(String key) => view.settings.lookOf(key) == PanelLook.covers;
    final gridded = [
      for (final panel in panels)
        if (panel.id == "artists" &&
            covers(video ? PanelKeys.shows : PanelKeys.musicArtists))
          panel.withGrid(
            host.coverGrid(
              host.artistTiles(rows.everything, shows: video),
              colors,
              id: "artists",
              tileWidth: size,
            ),
          )
        else if (panel.id == "albums" &&
            covers(video ? PanelKeys.seasons : PanelKeys.musicAlbums))
          switch (host.albumGrid(
            colors,
            all: rows.everything,
            shows: video,
            id: "albums",
            size: size,
          )) {
            final grid? => panel.withGrid(grid),
            null => panel,
          }
        else
          panel,
    ];
    return [
      for (final panel in gridded)
        switch (host.panelKey(panel.id)) {
          final key? => panel.withSpace((
            key: key,
            onMenu: host.spaceMenu(key),
          )),
          null => panel,
        },
    ];
  }

  /// The panels of the split layout, or none for the others.
  List<PanelSpec>? _splitPanels(
    MusicRows rows,
    BoxConstraints constraints,
    PaneCovers? covers,
  ) {
    final view = host.view;
    final source = rows.source;
    final layout = rows.layout;
    final isMovies = rows.isMovies;
    final video = rows.video;
    final articles = sortArticlesOf(
      view.localizations,
      ignore: view.settings.ignoreArticles,
    );
    final parseCollaborators =
        !video &&
        !isMovies &&
        !(source?.podcast ?? false) &&
        !(source?.audiobooks ?? false) &&
        view.settings.parseCollaborators;
    final splitAmpersands = parseCollaborators && view.settings.splitAmpersands;
    final everything = rows.everything;
    final dates = rows.dates;
    return (layout == MusicLayout.split || layout == MusicLayout.covers) &&
            isMovies
        ? moviePanels(
            view.localizations,
            everything,
            source?.lists ?? const {},
            sorts: host.viewSettings.panelSorts,
            onSort: host.viewSettings.sortPanel,
            categories: host.picks.categories,
            lists: host.picks.lists,
            onCategory: host.picks.pickCategory,
            onAllCategories: host.picks.pickNoCategories,
            onList: host.picks.pickList,
            onAllLists: host.picks.pickNoLists,
            onMenu: view.onContextMenu,
          )
        : layout == MusicLayout.split
        ? musicPanels(
            view.localizations,
            articles: articles,
            display: nameDisplay(
              articles,
              atEnd: view.settings.articlesAtEnd,
            ),
            MusicStats.of(
              everything,
              host.picks.artists,
              parseCollaborators: parseCollaborators,
              splitAmpersands: splitAmpersands,
              hidden: view.settings.hideGuestArtists && parseCollaborators
                  ? rows.library.guestOnlyArtists(
                      splitAmpersands: splitAmpersands,
                    )
                  : const {},
            ),
            onMenu: (panel, name) => host.panelMenu(
              panel,
              name,
              everything,
            ),
            sorts: host.viewSettings.panelSorts,
            onSort: host.viewSettings.sortPanel,
            artists: host.picks.artists,
            albums: host.picks.albums,
            onAll: host.picks.pickAll,
            onArtist: host.picks.pickArtist,
            onAlbum: host.picks.pickAlbumOnly,
            onAllAlbums: host.picks.pickNoAlbums,
            shows: video,
            unwatchedShows: video
                ? unwatchedSpecs(
                    everything,
                    (t) => t.artist,
                  )
                : null,
            unwatchedSeasons: video
                ? unwatchedSpecs(
                    everything,
                    (t) => t.album,
                    only: (t) =>
                        host.picks.artists.isEmpty ||
                        host.picks.artists.contains(
                          t.artist,
                        ),
                  )
                : null,
            showDates: video && host.viewSettings.videoSort != VideoSort.name
                ? dates
                : null,
            artistCover: covers == null || !covers.artistPanel
                ? null
                : (name) => PaneCover.artist(covers, name),
            albumCover: covers == null || !covers.albumPanel
                ? null
                : (title) => PaneCover.album(covers, title),
          )
        : null;
  }

  /// The genre and quality of [track], or null when none is known.
  static String? _facts(TrackTags track) {
    final facts = [
      if (track.genres.isNotEmpty) track.genres.join(", "),
      if (track.bitrate != null) "${track.bitrate} kbps",
      if (track.sampleRate != null)
        "${(track.sampleRate! / 1000).toStringAsFixed(1)} kHz",
    ];
    return facts.isEmpty ? null : facts.join("  ·  ");
  }

  /// What the details say of each track selected, in the order they were
  /// picked; empty unless there are several.
  List<Details> _selectedDetails(List<TrackTags> tracks) {
    if (host.picks.selected.length < 2) return const [];
    final byPath = {for (final t in tracks) t.path: t};
    final view = host.view;
    final loader = view.coverLoader;
    return [
      for (final path in host.picks.selected)
        if (byPath[path] case final track?)
          Details(
            title: track.title ?? TrackItem.label(track),
            meta: [
              ?track.artist,
              ?track.album,
              if (track.duration != null) TrackItem.time(track.duration),
            ].join("  ·  "),
            text: track.description ?? _facts(track),
            cover: loader == null
                ? null
                : Cover(track.path, () async {
                    final bytes = await loader(track.path);
                    return bytes == null ? null : MemoryImage(bytes);
                  }),
          ),
    ];
  }

  /// What the details panel says under the music: the track selected, else
  /// the one album or artist picked; null when there is nothing to say.
  Details? _musicDetails(List<TrackTags> tracks) {
    final view = host.view;
    final loader = view.coverLoader;
    Cover? coverOf(TrackTags track) => loader == null
        ? null
        : Cover(track.path, () async {
            final bytes = await loader(track.path);
            return bytes == null ? null : MemoryImage(bytes);
          });
    final selected = host.picks.selected.isEmpty
        ? null
        : tracks.where((t) => t.path == host.picks.selected.last).firstOrNull;
    if (selected != null) {
      return Details(
        title: selected.title ?? TrackItem.label(selected),
        meta: [
          ?selected.artist,
          ?selected.album,
          if (selected.duration != null) TrackItem.time(selected.duration),
        ].join("  ·  "),
        text: selected.description ?? _facts(selected),
        cover: coverOf(selected),
      );
    }
    final String? name = host.picks.albums.length == 1
        ? host.picks.albums.single
        : (host.picks.artists.length == 1 ? host.picks.artists.single : null);
    if (name == null || tracks.isEmpty) return null;
    final first = tracks.first;
    // The picture of what is picked: a season's or show's poster, an
    // artist's picture; else the first track's cover.
    final url = host.picks.albums.length == 1
        ? first.seasonImageUrl
        : first.showImageUrl ?? first.artistImageUrl;
    return Details(
      title: name,
      meta: [
        if (host.picks.albums.length == 1) ?first.artist,
        view.localizations.mlTrackCount(tracks.length),
      ].join("  ·  "),
      text: host.picks.albums.isEmpty ? first.showDescription : null,
      cover: url == null
          ? coverOf(first)
          : Cover(url, () async => view.coverProvider(url)),
    );
  }
}
