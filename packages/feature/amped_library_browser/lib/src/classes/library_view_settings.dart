import "dart:convert";

import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

import "../screens/library_view.dart";

/// What the Media Library remembers between runs: the source and the
/// artists, albums or podcasts picked in it, how the episodes are sorted,
/// the order of their columns, and the folded sections of the tree.
@immutable
class LibraryViewSettings {
  const LibraryViewSettings({
    this.sourceId = localSourceId,
    this.artists = const {},
    this.albums = const {},
    this.sortColumn = LibraryColumn.published,
    this.sortAscending = false,
    this.columns = LibraryColumn.podcast,
    this.musicColumns = LibraryColumn.music,
    this.bookColumns = LibraryColumn.book,
    this.movieColumns = LibraryColumn.movies,
    this.showColumns = LibraryColumn.shows,
    this.bookSortColumn,
    this.bookSortAscending = true,
    this.musicSortColumn,
    this.musicSortAscending = true,
    this.parseCollaborators = false,
    this.splitAmpersands = false,
    this.hideGuestArtists = false,
    this.verifyArtists = false,
    this.albumArtwork = false,
    this.bookArtwork = false,
    this.podcastArtwork = false,
    this.ignoreArticles = false,
    this.articlesAtEnd = false,
    this.musicLayout = MusicLayout.drill,
    this.bookLayout = MusicLayout.split,
    this.movieLayout = MusicLayout.tracks,
    this.podcastLayout = MusicLayout.browser,
    this.stationLayout = MusicLayout.tracks,
    this.videoSort = VideoSort.name,
    this.videoFilter = VideoFilter.all,
    this.coverSizes = const {},
    this.hideWatched = false,
    this.videoThumbnails = false,
    this.treeWidth = 0,
    this.browserWidth = 0,
    this.hideListened = false,
    this.panelSorts = const {},
    this.splitShares = const {},
    this.splitFraction = 0.4,
    this.columnWidths = const {},
    this.collapsed = const {},
    this.tabOrder = const [],
    this.coverCollapsed = false,
    this.detailsExtra = 0,
    this.hiddenColumns = const {},
    this.panelLooks = const {},
    this.hiddenArtwork = const {},
  });

  final String sourceId;
  final Set<String> artists;
  final Set<String> albums;
  final LibraryColumn sortColumn;
  final bool sortAscending;

  /// The columns of podcast episodes, in the order they are shown.
  final List<LibraryColumn> columns;

  /// The columns of music, in the order they are shown, and how the music
  /// is sorted (null: as the library has it).
  final List<LibraryColumn> musicColumns;

  /// The columns of the parts of audiobooks, in order, and how they are
  /// sorted (null: by book, then part).
  final List<LibraryColumn> bookColumns;

  /// The columns of movies and of the episodes of TV shows.
  final List<LibraryColumn> movieColumns;
  final List<LibraryColumn> showColumns;
  final LibraryColumn? bookSortColumn;
  final bool bookSortAscending;
  final LibraryColumn? musicSortColumn;
  final bool musicSortAscending;

  /// Whether artist tags are split into their credited collaborators.
  final bool parseCollaborators;

  /// Whether `&` separates collaborators when [parseCollaborators] is on.
  final bool splitAmpersands;

  /// Whether artists who are only ever guests on another artist's track are
  /// left out of the artist lists, when [parseCollaborators] is on.
  final bool hideGuestArtists;

  /// Whether an online service is asked which names are one artist's, when
  /// [parseCollaborators] is on.
  final bool verifyArtists;

  /// Whether the rows of music show the album's artwork before them.
  final bool albumArtwork;

  /// Whether the rows of an audiobook's parts show its artwork before them.
  final bool bookArtwork;

  /// Whether the rows of a podcast's episodes show its artwork before them.
  final bool podcastArtwork;

  /// Whether sorting skips a leading article (The, A, An) in names.
  final bool ignoreArticles;

  /// Whether artist and album names are listed with the article at the end
  /// (`XX, The`) when [ignoreArticles] is on.
  final bool articlesAtEnd;

  /// How music is laid out, and how much of the height the artist and album
  /// panels have in the split layout, 0 to 1.
  final MusicLayout musicLayout;

  /// How audiobooks are laid out: split by default.
  final MusicLayout bookLayout;

  /// How movies and podcasts are laid out.
  final MusicLayout movieLayout;
  final MusicLayout podcastLayout;

  /// Whether radio stations are a list or a grid of their logos.
  final MusicLayout stationLayout;

  /// How movies and shows are ordered, and which are listed.
  final VideoSort videoSort;
  final VideoFilter videoFilter;

  /// How wide the covers are, by what is shown.
  final Map<String, double> coverSizes;

  /// Whether what was watched (movies, shows) or listened to (podcasts,
  /// audiobooks) is left out.
  final bool hideWatched;

  /// Whether videos without a poster show a frame of the video itself in
  /// their place, on a phone, which can read one from the video.
  final bool videoThumbnails;

  /// How wide the tree of sources and the list of artists were dragged to
  /// (0: as they start).
  final double treeWidth;
  final double browserWidth;
  final bool hideListened;

  /// How each split panel is sorted (the column of its headings, and
  /// ascending), and the share of the width each panel of a split layout
  /// has.
  final Map<String, (int, bool)> panelSorts;
  final Map<String, List<double>> splitShares;
  final double splitFraction;

  /// The widths columns were dragged to; the others have their usual one.
  final Map<LibraryColumn, double> columnWidths;
  final Set<String> collapsed;

  /// The ids of the sections in the order their tabs were dragged into; empty
  /// until one is.
  final List<String> tabOrder;

  /// Whether the details panel is folded away, and how much taller than
  /// usual it was dragged.
  final bool coverCollapsed;
  final double detailsExtra;

  /// The columns that were hidden, in every table.
  final Set<LibraryColumn> hiddenColumns;

  /// How each panel shows what it lists, by [PanelKeys]; a panel not here is
  /// a list (with covers for the artists and albums of music when
  /// [albumArtwork] is on, for the podcast list when [podcastArtwork] is on,
  /// and for the audiobook panels when [bookArtwork] is on).
  final Map<String, PanelLook> panelLooks;

  /// The panels, by [PanelKeys], whose artwork was hidden from their menus.
  /// Each keeps its look in [panelLooks], to come back to.
  final Set<String> hiddenArtwork;

  /// How the panel [key] shows what it lists: a plain list while its artwork
  /// is hidden.
  PanelLook lookOf(String key) => hiddenArtwork.contains(key)
      ? PanelLook.list
      : panelLooks[key] ?? _fallbackLook(key);

  /// The look a panel falls back to when nothing was chosen for it: covers
  /// in the list when the source's artwork toggle is on, a plain list
  /// otherwise.
  PanelLook _fallbackLook(String key) {
    if (key == PanelKeys.musicArtists || key == PanelKeys.musicAlbums) {
      return albumArtwork ? PanelLook.listCovers : PanelLook.list;
    }
    if (key == PanelKeys.podcasts) {
      return podcastArtwork ? PanelLook.listCovers : PanelLook.list;
    }
    if (key == PanelKeys.bookAuthors ||
        key == PanelKeys.bookSeries ||
        key == PanelKeys.books) {
      return bookArtwork ? PanelLook.listCovers : PanelLook.list;
    }
    return PanelLook.list;
  }

  /// These settings with the panel [key] shown as [look].
  LibraryViewSettings withPanelLook(String key, PanelLook look) => copyWith(
    panelLooks: {...panelLooks, key: look},
    hiddenArtwork: {...hiddenArtwork}..remove(key),
  );

  /// These settings with the artwork of [key] shown or hidden.
  ///
  /// A track table's key sets the artwork switch of its kind, and the panels
  /// that followed the switch keep the look they had. A panel shown again
  /// gets the look it had, or covers before its rows where it had none.
  LibraryViewSettings withArtworkShown(String key, bool shown) {
    final following = switch (key) {
      PanelKeys.musicTracks => const [
        PanelKeys.musicArtists,
        PanelKeys.musicAlbums,
      ],
      PanelKeys.bookParts => const [
        PanelKeys.bookAuthors,
        PanelKeys.bookSeries,
        PanelKeys.books,
      ],
      PanelKeys.podcastEpisodes => const [PanelKeys.podcasts],
      _ => null,
    };
    if (following != null) {
      return copyWith(
        panelLooks: {
          for (final panel in following) panel: _fallbackLook(panel),
          ...panelLooks,
        },
        albumArtwork: key == PanelKeys.musicTracks ? shown : null,
        bookArtwork: key == PanelKeys.bookParts ? shown : null,
        podcastArtwork: key == PanelKeys.podcastEpisodes ? shown : null,
      );
    }
    if (!shown) return copyWith(hiddenArtwork: {...hiddenArtwork, key});
    final restored = copyWith(hiddenArtwork: {...hiddenArtwork}..remove(key));
    return restored.lookOf(key) == PanelLook.list
        ? restored.withPanelLook(key, PanelLook.listCovers)
        : restored;
  }

  /// These settings with another [sourceId], or other ways of sorting and
  /// filtering; [musicSortColumn] null leaves it and [clearMusicSort] clears it, the
  /// same for [bookSortColumn] and [clearBookSort].
  LibraryViewSettings copyWith({
    String? sourceId,
    LibraryColumn? sortColumn,
    bool? sortAscending,
    LibraryColumn? musicSortColumn,
    bool clearMusicSort = false,
    bool? musicSortAscending,
    LibraryColumn? bookSortColumn,
    bool clearBookSort = false,
    bool? bookSortAscending,
    VideoSort? videoSort,
    VideoFilter? videoFilter,
    bool? hideWatched,
    bool? videoThumbnails,
    bool? hideListened,
    bool? parseCollaborators,
    bool? splitAmpersands,
    bool? hideGuestArtists,
    bool? verifyArtists,
    bool? albumArtwork,
    bool? bookArtwork,
    bool? podcastArtwork,
    bool? ignoreArticles,
    bool? articlesAtEnd,
    Map<String, PanelLook>? panelLooks,
    Set<String>? hiddenArtwork,
  }) => LibraryViewSettings(
    sourceId: sourceId ?? this.sourceId,
    artists: artists,
    albums: albums,
    sortColumn: sortColumn ?? this.sortColumn,
    sortAscending: sortAscending ?? this.sortAscending,
    columns: columns,
    musicColumns: musicColumns,
    bookColumns: bookColumns,
    movieColumns: movieColumns,
    showColumns: showColumns,
    bookSortColumn: clearBookSort
        ? null
        : bookSortColumn ?? this.bookSortColumn,
    bookSortAscending: bookSortAscending ?? this.bookSortAscending,
    musicSortColumn: clearMusicSort
        ? null
        : musicSortColumn ?? this.musicSortColumn,
    musicSortAscending: musicSortAscending ?? this.musicSortAscending,
    parseCollaborators: parseCollaborators ?? this.parseCollaborators,
    splitAmpersands: splitAmpersands ?? this.splitAmpersands,
    hideGuestArtists: hideGuestArtists ?? this.hideGuestArtists,
    verifyArtists: verifyArtists ?? this.verifyArtists,
    albumArtwork: albumArtwork ?? this.albumArtwork,
    bookArtwork: bookArtwork ?? this.bookArtwork,
    podcastArtwork: podcastArtwork ?? this.podcastArtwork,
    ignoreArticles: ignoreArticles ?? this.ignoreArticles,
    articlesAtEnd: articlesAtEnd ?? this.articlesAtEnd,
    musicLayout: musicLayout,
    bookLayout: bookLayout,
    movieLayout: movieLayout,
    podcastLayout: podcastLayout,
    stationLayout: stationLayout,
    videoSort: videoSort ?? this.videoSort,
    videoFilter: videoFilter ?? this.videoFilter,
    coverSizes: coverSizes,
    hideWatched: hideWatched ?? this.hideWatched,
    videoThumbnails: videoThumbnails ?? this.videoThumbnails,
    treeWidth: treeWidth,
    browserWidth: browserWidth,
    hideListened: hideListened ?? this.hideListened,
    panelSorts: panelSorts,
    splitShares: splitShares,
    splitFraction: splitFraction,
    columnWidths: columnWidths,
    collapsed: collapsed,
    tabOrder: tabOrder,
    coverCollapsed: coverCollapsed,
    detailsExtra: detailsExtra,
    hiddenColumns: hiddenColumns,
    panelLooks: panelLooks ?? this.panelLooks,
    hiddenArtwork: hiddenArtwork ?? this.hiddenArtwork,
  );

  static const _key = "amped.library_view";

  /// Whether any settings were saved.
  static bool saved(KeyValueStore store) => store.containsKey(_key);

  /// The saved settings, or the defaults when there are none or they can't
  /// be read.
  // ignore: prefer_constructors_over_static_methods
  static LibraryViewSettings load(KeyValueStore store) {
    final text = store.getString(_key);
    if (text == null) return const LibraryViewSettings();
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      LibraryColumn? column(Object? name) =>
          LibraryColumn.values.where((c) => c.name == name).firstOrNull;
      Set<String> strings(Object? list) => {
        for (final item in (list as List<dynamic>? ?? const []))
          if (item is String) item,
      };
      // The saved order of [usual]'s columns; columns added since stay
      // shown, after the saved ones.
      List<LibraryColumn> ordered(Object? names, List<LibraryColumn> usual) => [
        ...{
          for (final name in (names as List<dynamic>? ?? const []))
            if (column(name) case final c? when usual.contains(c)) c,
          ...usual,
        },
      ];
      return LibraryViewSettings(
        sourceId: json["source"] as String? ?? localSourceId,
        artists: strings(json["artists"]),
        albums: strings(json["albums"]),
        sortColumn: column(json["sortColumn"]) ?? LibraryColumn.published,
        sortAscending: json["sortAscending"] as bool? ?? false,
        columns: ordered(json["columns"], LibraryColumn.podcast),
        musicColumns: ordered(json["musicColumns"], LibraryColumn.music),
        bookColumns: ordered(json["bookColumns"], LibraryColumn.book),
        movieColumns: ordered(json["movieColumns"], LibraryColumn.movies),
        showColumns: ordered(json["showColumns"], LibraryColumn.shows),
        bookSortColumn: column(json["bookSortColumn"]),
        bookSortAscending: json["bookSortAscending"] as bool? ?? true,
        musicSortColumn: column(json["musicSortColumn"]),
        musicSortAscending: json["musicSortAscending"] as bool? ?? true,
        parseCollaborators: json["parseCollaborators"] as bool? ?? false,
        splitAmpersands: json["splitAmpersands"] as bool? ?? false,
        hideGuestArtists: json["hideGuestArtists"] as bool? ?? false,
        verifyArtists: json["verifyArtists"] as bool? ?? false,
        albumArtwork: json["albumArtwork"] as bool? ?? false,
        bookArtwork: json["bookArtwork"] as bool? ?? false,
        podcastArtwork: json["podcastArtwork"] as bool? ?? false,
        ignoreArticles: json["ignoreArticles"] as bool? ?? false,
        articlesAtEnd: json["articlesAtEnd"] as bool? ?? false,
        musicLayout: MusicLayout.values.firstWhere(
          (layout) => layout.name == json["musicLayout"],
          orElse: () => MusicLayout.drill,
        ),
        bookLayout: MusicLayout.values.firstWhere(
          (layout) => layout.name == json["bookLayout"],
          orElse: () => MusicLayout.split,
        ),
        movieLayout: MusicLayout.values.firstWhere(
          (layout) => layout.name == json["movieLayout"],
          orElse: () => MusicLayout.tracks,
        ),
        podcastLayout: MusicLayout.values.firstWhere(
          (layout) => layout.name == json["podcastLayout"],
          orElse: () => MusicLayout.browser,
        ),
        stationLayout: json["stationLayout"] == MusicLayout.covers.name
            ? MusicLayout.covers
            : MusicLayout.tracks,
        videoSort: VideoSort.values.firstWhere(
          (sort) => sort.name == json["videoSort"],
          orElse: () => VideoSort.name,
        ),
        videoFilter: VideoFilter.values.firstWhere(
          (filter) => filter.name == json["videoFilter"],
          orElse: () => VideoFilter.all,
        ),
        hideWatched: json["hideWatched"] as bool? ?? false,
        videoThumbnails: json["videoThumbnails"] as bool? ?? false,
        treeWidth: switch (json["treeWidth"]) {
          final num width when width > 0 && width < 5000 => width.toDouble(),
          _ => 0,
        },
        browserWidth: switch (json["browserWidth"]) {
          final num width when width > 0 && width < 5000 => width.toDouble(),
          _ => 0,
        },
        hideListened: json["hideListened"] as bool? ?? false,
        coverSizes: {
          for (final entry
              in (json["coverSizes"] as Map<String, dynamic>? ?? const {})
                  .entries)
            if (entry.value case final num size when size > 0 && size < 1000)
              entry.key: size.toDouble(),
        },
        panelSorts: {
          for (final entry
              in (json["panelSorts"] as Map<String, dynamic>? ?? const {})
                  .entries)
            if (entry.value case [final int column, final bool ascending])
              if (column >= 0 && column < 4) entry.key: (column, ascending),
        },
        splitShares: {
          for (final entry
              in (json["splitShares"] as Map<String, dynamic>? ?? const {})
                  .entries)
            if (entry.value case final List<dynamic> list)
              if (list.every((share) => share is num && share > 0))
                entry.key: [
                  for (final share in list) (share as num).toDouble(),
                ],
        },
        splitFraction: switch (json["splitFraction"]) {
          final num fraction when fraction >= 0.1 && fraction <= 0.9 =>
            fraction.toDouble(),
          _ => 0.4,
        },
        columnWidths: {
          for (final entry
              in (json["columnWidths"] as Map<String, dynamic>? ?? const {})
                  .entries)
            if (column(entry.key) case final c?)
              if (entry.value case final num width when width > 0)
                c: width.toDouble(),
        },
        collapsed: strings(json["collapsed"]),
        tabOrder: [...strings(json["tabOrder"])],
        coverCollapsed: json["coverCollapsed"] as bool? ?? false,
        hiddenColumns: {
          for (final name
              in (json["hiddenColumns"] as List<dynamic>? ?? const []))
            if (column(name) case final c? when c != LibraryColumn.title) c,
        },
        hiddenArtwork: {
          if (json["hiddenArtwork"] case final List<dynamic> panels)
            ...panels.whereType<String>(),
        },
        panelLooks: {
          for (final entry
              in (json["panelLooks"] as Map<String, dynamic>? ?? const {})
                  .entries)
            if (PanelKeys.all.contains(entry.key))
              if (PanelLook.values
                      .where((look) => look.name == entry.value)
                      .firstOrNull
                  case final look?)
                entry.key: look,
        },
        detailsExtra: switch (json["detailsExtra"]) {
          final num extra when extra >= 0 && extra < 5000 => extra.toDouble(),
          _ => 0,
        },
      );
    } on Object catch (error) {
      Arcane.log(
        "Could not read the Media Library settings",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "LibraryViewSettings",
      );
      return const LibraryViewSettings();
    }
  }

  Future<void> save(KeyValueStore store) => store.setString(
    _key,
    jsonEncode({
      "source": sourceId,
      "artists": artists.toList(),
      "albums": albums.toList(),
      "sortColumn": sortColumn.name,
      "sortAscending": sortAscending,
      "columns": [for (final column in columns) column.name],
      "musicColumns": [for (final column in musicColumns) column.name],
      "bookColumns": [for (final column in bookColumns) column.name],
      "movieColumns": [for (final column in movieColumns) column.name],
      "showColumns": [for (final column in showColumns) column.name],
      "bookSortColumn": bookSortColumn?.name,
      "bookSortAscending": bookSortAscending,
      "musicSortColumn": musicSortColumn?.name,
      "musicSortAscending": musicSortAscending,
      "parseCollaborators": parseCollaborators,
      "splitAmpersands": splitAmpersands,
      "hideGuestArtists": hideGuestArtists,
      "verifyArtists": verifyArtists,
      "albumArtwork": albumArtwork,
      "bookArtwork": bookArtwork,
      "podcastArtwork": podcastArtwork,
      "ignoreArticles": ignoreArticles,
      "articlesAtEnd": articlesAtEnd,
      "musicLayout": musicLayout.name,
      "bookLayout": bookLayout.name,
      "movieLayout": movieLayout.name,
      "podcastLayout": podcastLayout.name,
      "stationLayout": stationLayout.name,
      "videoSort": videoSort.name,
      "videoFilter": videoFilter.name,
      "coverSizes": coverSizes,
      "hideWatched": hideWatched,
      "videoThumbnails": videoThumbnails,
      "treeWidth": treeWidth,
      "browserWidth": browserWidth,
      "hideListened": hideListened,
      "panelSorts": {
        for (final entry in panelSorts.entries)
          entry.key: [entry.value.$1, entry.value.$2],
      },
      "splitShares": splitShares,
      "splitFraction": splitFraction,
      "columnWidths": {
        for (final entry in columnWidths.entries) entry.key.name: entry.value,
      },
      "collapsed": collapsed.toList(),
      "tabOrder": tabOrder,
      "coverCollapsed": coverCollapsed,
      "detailsExtra": detailsExtra,
      "panelLooks": {
        for (final entry in panelLooks.entries) entry.key: entry.value.name,
      },
      "hiddenColumns": [for (final column in hiddenColumns) column.name],
      "hiddenArtwork": hiddenArtwork.toList(),
    }),
  );
}
