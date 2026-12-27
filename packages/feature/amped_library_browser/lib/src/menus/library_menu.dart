import "dart:async";
import "dart:ui" show Locale;

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter/foundation.dart" show VoidCallback;
import "package:window_dock/window_dock.dart";

import "../generated/library_browser_localizations.dart";

/// The Media Library panel a menu was raised in, by its `PanelKeys` key, and
/// whether it shows artwork now.
typedef PanelArtwork = ({String panel, bool shown});

/// The kind of content an artwork menu entry toggles: the covers Preferences
/// toggles for it, and no others — movies and shows have no artwork setting.
enum LibraryArtworkKind {
  /// Music: the album covers beside rows and albums.
  music,

  /// Audiobooks: the covers of their books.
  books,

  /// Podcasts: the artwork of their episodes.
  podcasts,
}

/// What the menus of bookmarks and their folders ask of the app.
abstract interface class BookmarkMenuActions {
  AppLocalizations get localizations;
  Bookmarks get bookmarks;

  /// Plays the bookmarks [ids], or with [play] false enqueues their items.
  Future<void> openBookmarks(List<int> ids, {required bool play});

  /// Asks for a new title of the bookmark [id].
  Future<void> renameBookmark(int id);

  /// Asks for the note of the bookmark [id].
  Future<void> editBookmarkNote(int id);

  /// Asks for the name of a new folder of [kind], and moves the bookmarks
  /// [ids] into it.
  Future<void> newBookmarkFolder(BookmarkKind kind, [List<int> ids]);

  /// Asks for a new name of the bookmark folder [id].
  Future<void> renameBookmarkFolder(int id);

  /// Writes the bookmarks of one [kind], those of the folder [folderId], or
  /// with neither all of them, to a file the user picks.
  Future<void> exportBookmarks({BookmarkKind? kind, int? folderId});
}

/// What the Media Library's menus ask of the app.
abstract interface class LibraryMenuActions implements BookmarkMenuActions {
  LibrarySourceManager get sources;
  MediaLibrary get library;
  Ratings get ratings;
  SavedPlaylists get savedPlaylists;

  /// Bookmarks the items at [paths].
  Future<void> bookmarkPaths(List<String> paths);

  /// Opens [paths] in the player: playing them, or adding them to the
  /// playlist.
  /// How often the track at a location was played.
  int playsOf(String location);

  Future<void> openPaths(List<String> paths, {required bool play});
  void revealPaths(List<String> paths);
  void showEditMetadata(List<String> paths);
  void showFileInfo(List<String> paths);

  /// Opens the information window of a podcast, audiobook or TV show.
  void showCollectionInfo(SourceCollection collection);

  /// Opens the form where [source] is edited.
  void editSource(RemoteSourceConfig source);

  /// Opens the choice of sources to add to the [kind] of section.
  void addSource(LibrarySourceKind kind);

  /// Asks whether to remove [source], and removes it when confirmed.
  Future<void> removeSource(RemoteSourceConfig source);

  /// Asks before unsubscribing [podcast]'s server from it.
  void unsubscribeServerPodcast(ServerPodcast podcast);

  /// Whether the Media Library shows the artwork of [kind] of content.
  bool artworkShown(LibraryArtworkKind kind);

  /// Shows or hides the artwork of [kind] of content in the Media Library,
  /// as Preferences toggles it.
  void toggleArtwork(LibraryArtworkKind kind);

  /// Shows or hides the artwork of the Media Library panel [panel], one of
  /// `PanelKeys`.
  void setPanelArtwork(String panel, bool shown);

  /// Adds [paths] to the saved playlist [id], or to a new one when null.
  Future<void> addToSavedPlaylist(int? id, List<String> paths);
  Future<void> openSavedPlaylist(int id, {required bool play});
  Future<void> renameSavedPlaylist(int id);
  Future<void> duplicateSavedPlaylist(int id);
  Future<void> exportSavedPlaylist(int id);
  Future<void> deleteSavedPlaylist(int id);
}

/// The menus of the Media Library: its tracks, its saved playlists and its
/// File menu.
abstract final class LibraryMenu {
  /// The Media Library's own strings, looked up from the app's
  /// localizations: the menus are built without a context, so the feature's
  /// receiver is found by name.
  static LibraryBrowserLocalizations _featureStrings(
    AppLocalizations localizations,
  ) => lookupLibraryBrowserLocalizations(
    Locale(localizations.localeName.split("_").first),
  );

  /// The "Generate playlist" submenu: for each criterion, a playlist built
  /// by [generate] that can be played, enqueued or saved as a new playlist.
  /// The playlist is built when an entry is chosen.
  static NativeMenuItem generateItem(
    AppLocalizations localizations, {
    required Future<List<String>> Function(PlaylistCriterion criterion)
    generate,
    required Future<void> Function(List<String> paths, {required bool play})
    open,
    required Future<void> Function(List<String> paths) save,
  }) => NativeMenuItem(
    label: localizations.mlMenuGenerate,
    children: [
      for (final (criterion, label) in [
        (PlaylistCriterion.similar, localizations.mlGenerateSimilar),
        (PlaylistCriterion.artist, localizations.mlGenerateSameArtist),
        (PlaylistCriterion.album, localizations.mlGenerateSameAlbum),
        (PlaylistCriterion.genre, localizations.mlGenerateSameGenre),
      ])
        NativeMenuItem(
          label: label,
          children: [
            NativeMenuItem(
              label: localizations.mlMenuPlay(2),
              onSelected: () => unawaited(
                generate(criterion).then((p) => open(p, play: true)),
              ),
            ),
            NativeMenuItem(
              label: localizations.mlMenuEnqueue(2),
              onSelected: () => unawaited(
                generate(criterion).then((p) => open(p, play: false)),
              ),
            ),
            NativeMenuItem(
              label: localizations.mlMenuNewPlaylist,
              onSelected: () => unawaited(generate(criterion).then(save)),
            ),
          ],
        ),
    ],
  );

  /// The "Generate playlist" entry for the items at [paths], as
  /// [generation] finds them; nothing when none of them can seed one.
  static List<NativeMenuItem> generateItems(
    AppLocalizations localizations,
    PlaylistGeneration generation,
    List<String> paths, {
    required Future<void> Function(List<String> paths, {required bool play})
    open,
    required Future<void> Function(List<String> paths) save,
    TrackTags? Function(String location)? tagsOf,
  }) {
    final seeds = generation.seedsOf(paths);
    if (seeds.isEmpty) return const [];
    return [
      generateItem(
        localizations,
        generate: (criterion) =>
            generation.generate(seeds, criterion, tagsOf: tagsOf),
        open: open,
        save: save,
      ),
    ];
  }

  static List<NativeMenuItem> _generateItems(
    LibraryMenuActions shell,
    List<String> paths,
  ) => generateItems(
    shell.localizations,
    PlaylistGeneration.forSources(
      shell.sources,
      local: shell.library,
      playsOf: shell.playsOf,
    ),
    paths,
    open: shell.openPaths,
    save: (generated) => shell.addToSavedPlaylist(null, generated),
  );

  /// The label of the entry that bookmarks [count] items.
  static String bookmarkLabel(AppLocalizations localizations, int count) =>
      _featureStrings(localizations).mlMenuBookmark(count);

  /// What a menu of the tracks at [paths] offers for bookmarks: keeping
  /// them, and for one item its own bookmarks.
  static List<NativeMenuItem> bookmarkEntries(
    LibraryMenuActions shell,
    List<String> paths,
  ) => [
    NativeMenuItem(
      label: bookmarkLabel(shell.localizations, paths.length),
      onSelected: () => unawaited(shell.bookmarkPaths(paths)),
    ),
    ...itemBookmarks(
      shell.localizations,
      shell.bookmarks,
      paths,
      (id) => unawaited(shell.openBookmarks([id], play: true)),
    ),
  ];

  /// The "Bookmarks" submenu of the item at [paths]: that of the whole item,
  /// then each position. Empty unless [paths] is one item with bookmarks.
  static List<NativeMenuItem> itemBookmarks(
    AppLocalizations localizations,
    Bookmarks bookmarks,
    List<String> paths,
    void Function(int id) onOpen,
  ) {
    if (paths.length != 1) return const [];
    final kept = bookmarks.forLocation(paths.single);
    if (kept.isEmpty) return const [];
    return [
      NativeMenuItem(
        label: localizations.bookmarks,
        children: [
          for (final bookmark in kept)
            NativeMenuItem(
              label: switch (bookmark.position) {
                null => bookmark.title,
                final position => formatDuration(position),
              },
              onSelected: () => onOpen(bookmark.id),
            ),
        ],
      ),
    ];
  }

  /// The menu of the bookmarks [ids], picked in one section's Bookmarks row.
  static List<NativeMenuItem> bookmarkContext(
    BookmarkMenuActions shell,
    List<int> ids,
  ) {
    final picked = [for (final id in ids) ?shell.bookmarks.byId(id)];
    if (picked.isEmpty) return const [];
    final localizations = shell.localizations;
    final l10n = _featureStrings(localizations);
    final kind = picked.first.kind;
    final folders = shell.bookmarks.foldersOf(kind);
    final kept = [for (final bookmark in picked) bookmark.id];
    return [
      NativeMenuItem(
        label: localizations.mlMenuPlay(kept.length),
        onSelected: () => unawaited(shell.openBookmarks(kept, play: true)),
      ),
      NativeMenuItem(
        label: localizations.mlMenuEnqueue(kept.length),
        onSelected: () => unawaited(shell.openBookmarks(kept, play: false)),
      ),
      const NativeMenuItem.separator(),
      if (kept.length == 1) ...[
        NativeMenuItem(
          label: l10n.mlMenuRenameBookmark,
          onSelected: () => unawaited(shell.renameBookmark(kept.single)),
        ),
        NativeMenuItem(
          label: l10n.mlMenuEditNote,
          onSelected: () => unawaited(shell.editBookmarkNote(kept.single)),
        ),
      ],
      NativeMenuItem(
        label: l10n.mlMenuMoveToFolder,
        children: [
          NativeMenuItem(
            label: l10n.mlMenuNewFolder,
            onSelected: () => unawaited(shell.newBookmarkFolder(kind, kept)),
          ),
          NativeMenuItem(
            label: l10n.mlMenuNoFolder,
            onSelected: () => unawaited(shell.bookmarks.move(kept, null)),
          ),
          if (folders.isNotEmpty) const NativeMenuItem.separator(),
          for (final folder in folders)
            NativeMenuItem(
              label: folder.name,
              onSelected: () =>
                  unawaited(shell.bookmarks.move(kept, folder.id)),
            ),
        ],
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: l10n.mlMenuRemoveBookmark,
        onSelected: () => unawaited(shell.bookmarks.remove(kept)),
      ),
    ];
  }

  /// The menu of the Bookmarks row that lists the bookmarks of [kind].
  static List<NativeMenuItem> bookmarkRowContext(
    BookmarkMenuActions shell,
    BookmarkKind kind,
  ) => [
    NativeMenuItem(
      label: shell.localizations.bookmarkExport,
      onSelected: () => unawaited(shell.exportBookmarks(kind: kind)),
    ),
  ];

  /// The menu of the bookmark folder [folderId]: deleting it keeps what it
  /// holds.
  static List<NativeMenuItem> bookmarkFolderContext(
    BookmarkMenuActions shell,
    int folderId,
  ) {
    final l10n = _featureStrings(shell.localizations);
    final folder = shell.bookmarks.folderById(folderId);
    if (folder == null) return const [];
    return [
      NativeMenuItem(
        label: l10n.mlMenuRenameFolder,
        onSelected: () => unawaited(shell.renameBookmarkFolder(folderId)),
      ),
      NativeMenuItem(
        label: shell.localizations.bookmarkExport,
        enabled: shell.bookmarks.all.any((b) => b.folderId == folder.id),
        onSelected: () => unawaited(shell.exportBookmarks(folderId: folderId)),
      ),
      NativeMenuItem(
        label: l10n.mlMenuDeleteFolder,
        onSelected: () => unawaited(shell.bookmarks.removeFolder(folderId)),
      ),
    ];
  }

  /// The menu of the heading of a [kind] of section: adding a source to it.
  /// Empty for a section that sources can't be added to.
  static List<NativeMenuItem> sectionContext(
    LibraryMenuActions shell,
    LibrarySourceKind kind,
  ) => switch (kind) {
    LibrarySourceKind.local ||
    LibrarySourceKind.videos ||
    LibrarySourceKind.remote ||
    LibrarySourceKind.podcasts ||
    LibrarySourceKind.audiobooks => [
      NativeMenuItem(
        label: shell.localizations.mobileAddSourceRow,
        onSelected: () => shell.addSource(kind),
      ),
    ],
    LibrarySourceKind.playlists ||
    LibrarySourceKind.statistics ||
    LibrarySourceKind.discs ||
    LibrarySourceKind.radio => const [],
  };

  /// The menu of a remote source in the list of sources (a right click or a
  /// long press), its movies and shows included: load it again, edit it,
  /// remove it. The same for every kind of server. Empty when [id] is of no
  /// remote source.
  static List<NativeMenuItem> sourceContext(
    LibraryMenuActions shell,
    String id,
  ) {
    final server = shell.sources.serverOf(id);
    if (server == null) return const [];
    final localizations = shell.localizations;
    return [
      NativeMenuItem(
        label: localizations.mlMenuRefreshSource,
        onSelected: () => unawaited(shell.sources.reload(server.id)),
      ),
      NativeMenuItem(
        label: localizations.libraryEditSource,
        onSelected: () => shell.editSource(server),
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: localizations.libraryRemoveSource,
        onSelected: () => unawaited(shell.removeSource(server)),
      ),
    ];
  }

  /// The entry that shows what is known of the single items at [paths]:
  /// episodes, movies or anything else.
  static String itemInfoLabel(
    AppLocalizations localizations,
    LibrarySourceManager sources,
    List<String> paths,
  ) {
    final count = paths.length;
    if (paths.isNotEmpty && paths.every(sources.isMovie)) {
      return localizations.viewMovieInfo(count);
    }
    if (paths.isNotEmpty &&
        paths.every(sources.isPodcast) &&
        !paths.every(sources.isBook)) {
      return localizations.viewEpisodeInfo(count);
    }
    return localizations.viewItemInfo(count);
  }

  /// The entry that shows what is known of [collection], a book or a show: a
  /// podcast has none, as the library's details panel says it.
  static String collectionInfoLabel(
    AppLocalizations localizations,
    SourceCollection collection,
  ) => collection.kind == SourceCollectionKind.book
      ? localizations.viewBookInfo
      : localizations.viewShowInfo;

  /// The Media Library's menu for the tracks at [paths] (right-click): what
  /// the playlist's context menu offers for files, plus playing and
  /// enqueueing them and removing them from the library. The labels are
  /// singular for one track and plural for several.
  static List<NativeMenuItem> context(
    LibraryMenuActions shell,
    List<String> paths, {
    PanelArtwork? panel,
    bool Function(String path)? showDetails,
  }) {
    final localizations = shell.localizations;
    final l10n = _featureStrings(localizations);
    final count = paths.length;
    final books = paths.isNotEmpty && paths.every(shell.sources.isBook);
    // Tracks of a server are no files here: there is nothing to remove from
    // the library, tag or reveal.
    final fromServer = paths.any(SourceLocation.isSource);
    // The artwork these tracks' menu toggles: the kind of content they are.
    // Movies and shows have no artwork setting of their own, so a selection
    // with any of them gets no entry.
    final artwork = switch (paths) {
      [] => null,
      _ when books => LibraryArtworkKind.books,
      _ when paths.every(shell.sources.isPodcast) =>
        LibraryArtworkKind.podcasts,
      _ when paths.every((path) => !shell.sources.isVideo(path)) =>
        LibraryArtworkKind.music,
      _ => null,
    };
    final generate = _generateItems(shell, paths);
    return [
      NativeMenuItem(
        label: localizations.mlMenuPlay(count),
        shortcut: "Enter",
        onSelected: () => unawaited(shell.openPaths(paths, play: true)),
      ),
      NativeMenuItem(
        label: localizations.mlMenuEnqueue(count),
        onSelected: () => unawaited(shell.openPaths(paths, play: false)),
      ),
      if (generate.isNotEmpty) const NativeMenuItem.separator(),
      ...generate,
      NativeMenuItem(
        label: localizations.mlMenuAddToPlaylist,
        children: [
          NativeMenuItem(
            label: localizations.mlMenuNewPlaylist,
            onSelected: () => unawaited(shell.addToSavedPlaylist(null, paths)),
          ),
          if (shell.savedPlaylists.playlists.isNotEmpty)
            const NativeMenuItem.separator(),
          for (final playlist in shell.savedPlaylists.playlists)
            NativeMenuItem(
              label: playlist.name,
              onSelected: () => unawaited(
                shell.addToSavedPlaylist(playlist.id, paths),
              ),
            ),
        ],
      ),
      ...downloadItems(shell.sources, localizations, paths),
      if (paths.isNotEmpty && paths.every(shell.sources.isPodcast)) ...[
        const NativeMenuItem.separator(),
        if (offersPlayed(shell.sources, paths))
          NativeMenuItem(
            label: books
                ? localizations.mlMenuMarkBookPlayed(count)
                : localizations.mlMenuMarkPlayed(count),
            onSelected: () =>
                unawaited(shell.sources.markPlayed(paths, played: true)),
          ),
        if (offersUnplayed(shell.sources, paths))
          NativeMenuItem(
            label: books
                ? localizations.mlMenuMarkBookUnplayed(count)
                : localizations.mlMenuMarkUnplayed(count),
            onSelected: () =>
                unawaited(shell.sources.markPlayed(paths, played: false)),
          ),
        const NativeMenuItem.separator(),
        NativeMenuItem(
          label: books
              ? localizations.mlMenuRefreshBooks
              : localizations.mlMenuRefreshPodcast,
          onSelected: () {
            for (final id in LibrarySourceManager.sourcesOf(paths)) {
              unawaited(shell.sources.checkForNewEpisodes(id, paths: paths));
            }
          },
        ),
      ],
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: localizations.mlMenuRate(count),
        children: ratingItems(shell.ratings, localizations, paths),
      ),
      ...bookmarkEntries(shell, paths),
      // A menu raised in a panel is about that panel alone.
      if (panel != null) ...[
        const NativeMenuItem.separator(),
        NativeMenuItem(
          label: panel.shown ? l10n.mlMenuHideArtwork : l10n.mlMenuShowArtwork,
          onSelected: () => shell.setPanelArtwork(panel.panel, !panel.shown),
        ),
      ] else if (artwork case final kind?) ...[
        const NativeMenuItem.separator(),
        NativeMenuItem(
          label: shell.artworkShown(kind)
              ? l10n.mlMenuHideArtwork
              : l10n.mlMenuShowArtwork,
          onSelected: () => shell.toggleArtwork(kind),
        ),
      ],
      if (fromServer) ...[
        const NativeMenuItem.separator(),
        // Podcasts and books check for new episodes above; the other kinds
        // of server track refresh the source they are on.
        if (paths.isNotEmpty &&
            paths.every(SourceLocation.isSource) &&
            !paths.every(shell.sources.isPodcast))
          NativeMenuItem(
            label: localizations.mlMenuRefreshSource,
            onSelected: () {
              for (final id in LibrarySourceManager.sourcesOf(paths)) {
                unawaited(shell.sources.reload(id));
              }
            },
          ),
        if (shell.sources.collectionOf(paths) case final collection?
            when collection.kind != SourceCollectionKind.podcast)
          NativeMenuItem(
            label: collectionInfoLabel(localizations, collection),
            onSelected: () => shell.showCollectionInfo(collection),
          )
        // Several episodes of a podcast have no information of their own.
        else if (count == 1 || !paths.every(shell.sources.isPodcast) || books)
          NativeMenuItem(
            label: itemInfoLabel(localizations, shell.sources, paths),
            onSelected: () {
              // An episode's details say more than the window does.
              if (count == 1 &&
                  !books &&
                  paths.every(shell.sources.isPodcast) &&
                  (showDetails?.call(paths.single) ?? false)) {
                return;
              }
              shell.showFileInfo(paths);
            },
          ),
      ],
      if (!fromServer) ...[
        const NativeMenuItem.separator(),
        NativeMenuItem(
          label: l10n.mlMenuRemove(count),
          onSelected: () => unawaited(shell.library.remove(paths)),
        ),
        const NativeMenuItem.separator(),
        NativeMenuItem(
          label: l10n.mlMenuEditMetadata(count),
          onSelected: () => shell.showEditMetadata(paths),
        ),
        NativeMenuItem(
          label: l10n.mlMenuFileInfo(count),
          onSelected: () => shell.showFileInfo(paths),
        ),
        const NativeMenuItem.separator(),
        NativeMenuItem(
          label: l10n.mlMenuExplore(count),
          onSelected: () => shell.revealPaths(paths),
        ),
      ],
      // Last and apart: it takes the whole podcast away.
      if (paths.isNotEmpty && paths.every(shell.sources.isPodcast))
        if (shell.sources.subscriptionOf(paths) case final subscription?) ...[
          const NativeMenuItem.separator(),
          NativeMenuItem(
            label: localizations.mlMenuUnsubscribe,
            onSelected: () => unawaited(shell.removeSource(subscription)),
          ),
        ] else if (shell.sources.serverPodcastOf(paths)
            case final podcast?) ...[
          const NativeMenuItem.separator(),
          NativeMenuItem(
            label: localizations.mlMenuUnsubscribe,
            onSelected: () => shell.unsubscribeServerPodcast(podcast),
          ),
        ],
    ];
  }

  /// Whether marking the episodes or books at [paths] as played would change
  /// something: one of them isn't heard to the end, or it isn't known.
  static bool offersPlayed(
    LibrarySourceManager sources,
    List<String> paths,
  ) => paths.any((path) => (_heard(sources, path) ?? 0) < 1);

  /// Whether marking them as not played would: one of them was started, or it
  /// isn't known.
  static bool offersUnplayed(
    LibrarySourceManager sources,
    List<String> paths,
  ) => paths.any((path) => (_heard(sources, path) ?? 1) > 0);

  /// How much of the item at [path] was heard, 0 to 1; null where it isn't
  /// known.
  static double? _heard(LibrarySourceManager sources, String path) {
    final local = sources.localFolders;
    final tags =
        sources.tagsOf(path) ??
        local?.books.tagsOf(path) ??
        local?.podcasts.tagsOf(path);
    return tags == null ? null : tags.progress ?? 0;
  }

  /// The entries that download the items at [paths] or delete their offline
  /// copies, with a separator before them; none when they can't be downloaded
  /// (local files, or no downloads in this build).
  static List<NativeMenuItem> downloadItems(
    LibrarySourceManager sources,
    AppLocalizations localizations,
    List<String> paths,
  ) {
    if (paths.isEmpty || !paths.every(sources.canDownload)) return const [];
    return [
      const NativeMenuItem.separator(),
      if (!paths.every(sources.isDownloaded))
        _downloadItem(sources, localizations, paths),
      if (paths.any(sources.isDownloaded))
        NativeMenuItem(
          label: localizations.mlMenuRemoveDownload,
          onSelected: () => unawaited(
            sources.removeDownloads(paths.where(sources.isDownloaded)),
          ),
        ),
    ];
  }

  /// The entry that downloads the items among [paths] that aren't yet, named
  /// with how many there are and, when the sources know all their sizes, the
  /// space they will take.
  static NativeMenuItem _downloadItem(
    LibrarySourceManager sources,
    AppLocalizations localizations,
    List<String> paths,
  ) {
    final l10n = _featureStrings(localizations);
    final wanted = [
      for (final path in paths)
        if (!sources.isDownloaded(path)) path,
    ];
    final size = sources.downloadSizeOf(wanted);
    return NativeMenuItem(
      label: size.unknown == 0 && size.bytes > 0
          ? l10n.mlMenuDownloadSized(
              wanted.length,
              formatBytes(size.bytes),
            )
          : localizations.mlMenuDownload(wanted.length),
      onSelected: () => unawaited(sources.download(wanted)),
    );
  }

  /// The context menu of a saved playlist in the Media Library's tree, or
  /// raised on its [tracks], which it then offers to bookmark.
  static List<NativeMenuItem> savedPlaylistContext(
    LibraryMenuActions shell,
    int id, {
    List<String> tracks = const [],
    PanelArtwork? artwork,
  }) {
    final localizations = shell.localizations;
    final l10n = _featureStrings(localizations);
    return [
      NativeMenuItem(
        label: localizations.mlMenuPlay(2),
        onSelected: () => unawaited(shell.openSavedPlaylist(id, play: true)),
      ),
      NativeMenuItem(
        label: localizations.mlMenuEnqueue(2),
        onSelected: () => unawaited(shell.openSavedPlaylist(id, play: false)),
      ),
      ..._generateItems(shell, [
        for (final item
            in shell.savedPlaylists.byId(id)?.items ??
                const <SavedPlaylistItem>[])
          item.location,
      ]),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: localizations.mlMenuRenamePlaylist,
        onSelected: () => unawaited(shell.renameSavedPlaylist(id)),
      ),
      NativeMenuItem(
        label: localizations.mlMenuDuplicatePlaylist,
        onSelected: () => unawaited(shell.duplicateSavedPlaylist(id)),
      ),
      NativeMenuItem(
        label: l10n.mlMenuExportPlaylist,
        onSelected: () => unawaited(shell.exportSavedPlaylist(id)),
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: localizations.mlMenuDeletePlaylist,
        onSelected: () => unawaited(shell.deleteSavedPlaylist(id)),
      ),
      if (tracks.isNotEmpty) ...[
        const NativeMenuItem.separator(),
        ...bookmarkEntries(shell, tracks),
      ],
      // Raised on a track of the playlist, whose pictures it can hide.
      if (artwork != null) ...[
        const NativeMenuItem.separator(),
        NativeMenuItem(
          label: artwork.shown
              ? l10n.mlMenuHideArtwork
              : l10n.mlMenuShowArtwork,
          onSelected: () =>
              shell.setPanelArtwork(artwork.panel, !artwork.shown),
        ),
      ],
    ];
  }

  /// The choices of a "Rate" menu for the items at [locations]: five stars
  /// down to none, with the rating they all have checked, or each of theirs
  /// marked when they differ. [onRate] rates instead of [ratings] alone.
  static List<NativeMenuItem> ratingItems(
    Ratings ratings,
    AppLocalizations localizations,
    List<String> locations, {
    Future<void> Function(List<String> locations, int stars)? onRate,
  }) {
    final current = {
      for (final location in locations) ratings.ratingOf(location),
    };
    final rate = onRate ?? ratings.rate;
    return [
      for (var stars = maxRating; stars >= 0; stars--)
        NativeMenuItem(
          label: stars == 0
              ? _featureStrings(localizations).noRating
              : "★" * stars,
          checkable: true,
          checked: current.length == 1 && current.contains(stars),
          mixed: current.length > 1 && current.contains(stars),
          onSelected: locations.isEmpty
              ? null
              : () => unawaited(rate(locations, stars)),
        ),
    ];
  }

  /// The entries of [mediaLibraryFile], with what they do passed in.
  static List<NativeMenuItem> fileItems({
    required AppLocalizations localizations,
    required bool libraryOpen,
    required VoidCallback onNew,
    required VoidCallback onImport,
    required VoidCallback onExport,
    required VoidCallback onAddMedia,
    required VoidCallback onAddPlaylist,
    required VoidCallback onToggleLibrary,
  }) {
    final l10n = _featureStrings(localizations);
    return [
      NativeMenuItem(
        label: l10n.mlNewPlaylist,
        shortcut: "Shift+Ins",
        onSelected: onNew,
      ),
      NativeMenuItem(
        label: l10n.mlImportPlaylist,
        onSelected: onImport,
      ),
      NativeMenuItem(
        label: l10n.mlExportPlaylist,
        onSelected: onExport,
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(label: l10n.mlAddMedia, onSelected: onAddMedia),
      NativeMenuItem(
        label: l10n.mlAddPlaylist,
        onSelected: onAddPlaylist,
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: libraryOpen ? l10n.mlCloseLibrary : l10n.mlOpenLibrary,
        shortcut: "Alt+L",
        onSelected: onToggleLibrary,
      ),
    ];
  }
}
