import "dart:async";
import "dart:ui" show Locale;

import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_radio/amped_radio.dart";
import "package:file_selector/file_selector.dart";
import "package:material_ui/material_ui.dart" show IconData, Icons;
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../app/bookmark_menu.dart";
import "mobile_playlists_page.dart" show anyPlaylistFile;
import "mobile_shell.dart";

/// What the Media Library of a phone or tablet does beyond its view: its
/// menus, and keeping saved playlists.
class MobileLibraryActions {
  const MobileLibraryActions(
    this.shell, {
    required this.tagsOf,
    required this.unsubscribe,
    required this.unsubscribeServer,
  });

  final MobileShell shell;

  /// The tags of a track of one of the library's sources, if one has it.
  final TrackTags? Function(String location) tagsOf;

  /// Takes the podcast subscription away once the user has confirmed it.
  final Future<void> Function(RemoteSourceConfig subscription) unsubscribe;

  /// Asks before unsubscribing a server from a podcast it holds.
  final Future<void> Function(ServerPodcast podcast) unsubscribeServer;

  /// [paths] as entries of a saved playlist, with their titles: a server's
  /// address names nothing a person would know.
  List<SavedPlaylistItem> itemsOf(List<String> paths) => _items(paths);

  List<SavedPlaylistItem> _items(List<String> paths) => [
    for (final path in paths)
      if (tagsOf(path) case final tags?)
        SavedPlaylistItem(path, title: _title(tags), duration: tags.duration)
      else
        SavedPlaylistItem(path),
  ];

  static String? _title(TrackTags tags) {
    final title = tags.title;
    final artist = tags.artist;
    if (title == null || artist == null || artist.isEmpty) return title;
    return "$artist - $title";
  }

  Future<void> newPlaylist([List<String> paths = const []]) async {
    final text = shell.localizations;
    final name = await shell.askName(
      text.mlPlaylistNamePrompt,
      text.mlPlaylistDefaultName,
    );
    if (name != null) await shell.savedPlaylists.create(name, _items(paths));
  }

  /// Reads a playlist file into a saved playlist, leaving the player's alone.
  Future<void> importPlaylist() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: const [anyPlaylistFile],
      );
      if (file == null) return;
      await shell.importPlaylist(file.path, file.name, load: false);
    } on Object catch (error) {
      Arcane.log(
        "Could not import the playlist",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileLibraryActions",
      );
      shell.showMessage(shell.localizations.mobileImportFailed);
    }
  }

  List<NativeMenuItem> _generateItems(List<String> paths) =>
      LibraryMenu.generateItems(
        shell.localizations,
        shell.generation,
        paths,
        open: (generated, {required play}) =>
            play ? shell.playTracks(generated) : shell.addToPlaylist(generated),
        save: newPlaylist,
      );

  /// The labels of the download entries the menus built last, which name a
  /// size and so can't be listed ahead.
  static final Set<String> _downloadLabels = {};

  /// The icons of the library's menus, by label. The labels that differ for
  /// one track and several have both.
  Map<String, IconData> get menuIcons {
    final text = shell.localizations;
    final feature = lookupLibraryBrowserLocalizations(
      Locale(text.localeName.split("_").first),
    );
    final radio = lookupRadioLocalizations(
      Locale(text.localeName.split("_").first),
    );
    return {
      radio.radioPlay: Icons.play_arrow,
      radio.radioAddToPlaylist: Icons.playlist_add,
      radio.radioAddFavorite: Icons.favorite_border,
      radio.radioRemoveFavorite: Icons.favorite,
      for (final count in [1, 2]) ...{
        text.mlMenuPlay(count): Icons.play_arrow,
        text.mlMenuEnqueue(count): Icons.playlist_play,
        text.mlMenuRate(count): Icons.star_outline,
        text.mlMenuMarkPlayed(count): Icons.check_circle_outline,
        text.mlMenuMarkUnplayed(count): Icons.radio_button_unchecked,
        text.mlMenuMarkBookPlayed(count): Icons.check_circle_outline,
        text.mlMenuMarkBookUnplayed(count): Icons.radio_button_unchecked,
      },
      for (final count in [1, 2]) ...{
        text.mlMenuDownload(count): Icons.download_outlined,
        text.viewEpisodeInfo(count): Icons.info_outline,
        text.viewBookInfo: Icons.info_outline,
        text.viewShowInfo: Icons.info_outline,
        text.viewMovieInfo(count): Icons.info_outline,
        text.viewItemInfo(count): Icons.info_outline,
      },
      text.mlMenuRemoveDownload: Icons.delete_outline,
      for (final count in [1, 2])
        LibraryMenu.bookmarkLabel(text, count): Icons.bookmark_add_outlined,
      text.bookmarks: Icons.bookmarks_outlined,
      text.bookmarkExport: Icons.file_upload_outlined,
      for (final label in _downloadLabels) label: Icons.download_outlined,
      text.mlMenuGenerate: Icons.auto_awesome,
      text.mlGenerateSimilar: Icons.hub_outlined,
      text.mlGenerateSameArtist: Icons.person_outline,
      text.mlGenerateSameAlbum: Icons.album_outlined,
      text.mlGenerateSameGenre: Icons.category_outlined,
      text.mlMenuAddToPlaylist: Icons.playlist_add,
      text.mlMenuNewPlaylist: Icons.add,
      text.mlMenuRefreshBooks: Icons.refresh,
      text.mlMenuRefreshPodcast: Icons.refresh,
      text.mlMenuUnsubscribe: Icons.remove_circle_outline,
      text.mobileMoveUp: Icons.arrow_upward,
      text.mobileMoveDown: Icons.arrow_downward,
      text.mobileRemoveFromPlaylist: Icons.remove_circle_outline,
      text.mlMenuRenamePlaylist: Icons.edit_outlined,
      text.mlMenuDuplicatePlaylist: Icons.copy,
      text.mlMenuDeletePlaylist: Icons.delete_outline,
      text.mlMenuRefreshSource: Icons.refresh,
      text.libraryEditSource: Icons.edit_outlined,
      text.libraryRemoveSource: Icons.delete_outline,
      feature.mlMenuRenameBookmark: Icons.edit_outlined,
      feature.mlMenuEditNote: Icons.notes,
      feature.mlMenuMoveToFolder: Icons.drive_file_move_outline,
      feature.mlMenuNewFolder: Icons.create_new_folder_outlined,
      feature.mlMenuNoFolder: Icons.folder_off_outlined,
      feature.mlMenuRemoveBookmark: Icons.delete_outline,
      feature.mlMenuRenameFolder: Icons.edit_outlined,
      feature.mlMenuDeleteFolder: Icons.delete_outline,
    };
  }

  Future<void> _play(List<String> paths) => shell.playTracks(paths);

  /// The menu of the tracks at [paths] (a long press), as the desktop's
  /// Media Library has it, with what a phone can do.
  List<NativeMenuItem> trackMenu(
    List<String> paths, {
    bool Function(String path)? showDetails,
  }) {
    final text = shell.localizations;
    final count = paths.length;
    final podcasts = paths.isNotEmpty && paths.every(shell.sources.isPodcast);
    final books = paths.isNotEmpty && paths.every(shell.sources.isBook);
    final downloads = LibraryMenu.downloadItems(shell.sources, text, paths);
    _downloadLabels
      ..clear()
      ..addAll([
        for (final item in downloads)
          if (!item.separator && item.label != text.mlMenuRemoveDownload)
            item.label,
      ]);
    return [
      NativeMenuItem(
        label: text.mlMenuPlay(count),
        onSelected: () => unawaited(_play(paths)),
      ),
      NativeMenuItem(
        label: text.mlMenuEnqueue(count),
        onSelected: () => unawaited(shell.addToPlaylist(paths)),
      ),
      ..._generateItems(paths),
      NativeMenuItem(
        label: text.mlMenuAddToPlaylist,
        children: [
          NativeMenuItem(
            label: text.mlMenuNewPlaylist,
            onSelected: () => unawaited(newPlaylist(paths)),
          ),
          if (shell.savedPlaylists.playlists.isNotEmpty)
            const NativeMenuItem.separator(),
          for (final playlist in shell.savedPlaylists.playlists)
            NativeMenuItem(
              label: playlist.name,
              onSelected: () => unawaited(
                shell.savedPlaylists.appendItems(playlist.id, _items(paths)),
              ),
            ),
        ],
      ),
      ...downloads,
      if (podcasts) ...[
        const NativeMenuItem.separator(),
        if (LibraryMenu.offersPlayed(shell.sources, paths))
          NativeMenuItem(
            label: books
                ? text.mlMenuMarkBookPlayed(count)
                : text.mlMenuMarkPlayed(count),
            onSelected: () =>
                unawaited(shell.sources.markPlayed(paths, played: true)),
          ),
        if (LibraryMenu.offersUnplayed(shell.sources, paths))
          NativeMenuItem(
            label: books
                ? text.mlMenuMarkBookUnplayed(count)
                : text.mlMenuMarkUnplayed(count),
            onSelected: () =>
                unawaited(shell.sources.markPlayed(paths, played: false)),
          ),
        NativeMenuItem(
          label: books ? text.mlMenuRefreshBooks : text.mlMenuRefreshPodcast,
          onSelected: () {
            for (final id in LibrarySourceManager.sourcesOf(paths)) {
              unawaited(shell.sources.checkForNewEpisodes(id, paths: paths));
            }
          },
        ),
        if (shell.sources.subscriptionOf(paths) case final subscription?)
          NativeMenuItem(
            label: text.mlMenuUnsubscribe,
            onSelected: () => unawaited(unsubscribe(subscription)),
          )
        else if (shell.sources.serverPodcastOf(paths) case final podcast?)
          NativeMenuItem(
            label: text.mlMenuUnsubscribe,
            onSelected: () => unawaited(unsubscribeServer(podcast)),
          ),
      ],
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: text.mlMenuRate(count),
        children: shell.ratingItems(paths),
      ),
      NativeMenuItem(
        label: LibraryMenu.bookmarkLabel(text, count),
        onSelected: () => unawaited(shell.bookmarkActions.addItems(paths)),
      ),
      ...itemBookmarkItems(text, shell.bookmarkActions, paths),
      if (shell.sources.collectionOf(paths) case final collection?
          when collection.kind != SourceCollectionKind.podcast)
        NativeMenuItem(
          label: LibraryMenu.collectionInfoLabel(text, collection),
          onSelected: () => unawaited(shell.showCollectionInfo(collection)),
        )
      // Several episodes of a podcast have no information of their own.
      else if (count == 1 || !podcasts || books)
        NativeMenuItem(
          label: LibraryMenu.itemInfoLabel(text, shell.sources, paths),
          onSelected: () {
            // An episode's details say more than the page does.
            if (count == 1 &&
                podcasts &&
                !books &&
                (showDetails?.call(paths.single) ?? false)) {
              return;
            }
            unawaited(shell.showItemInfo(paths));
          },
        ),
    ];
  }

  /// The menu of tracks of the saved playlist [id], the entries at [indices]:
  /// a mouse has the Delete key and Alt+arrows for what this adds.
  List<NativeMenuItem> playlistTrackMenu(
    int id,
    List<int> indices,
    List<String> paths,
  ) {
    final text = shell.localizations;
    final length = shell.savedPlaylists.byId(id)?.items.length ?? 0;
    return [
      ...trackMenu(paths),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: text.mobileMoveUp,
        enabled: indices.isNotEmpty && indices.first > 0,
        onSelected: () =>
            unawaited(shell.savedPlaylists.nudge(id, indices, -1)),
      ),
      NativeMenuItem(
        label: text.mobileMoveDown,
        enabled: indices.isNotEmpty && indices.last < length - 1,
        onSelected: () => unawaited(shell.savedPlaylists.nudge(id, indices, 1)),
      ),
      NativeMenuItem(
        label: text.mobileRemoveFromPlaylist,
        onSelected: () => unawaited(shell.savedPlaylists.removeAt(id, indices)),
      ),
    ];
  }

  /// The menu of the saved playlist [id] itself.
  List<NativeMenuItem> playlistMenu(int id, {void Function(int id)? rename}) {
    final text = shell.localizations;
    final playlist = shell.savedPlaylists.byId(id);
    if (playlist == null) return const [];
    final paths = [for (final item in playlist.items) item.location];
    return [
      NativeMenuItem(
        label: text.mlMenuPlay(2),
        enabled: paths.isNotEmpty,
        onSelected: () => unawaited(_play(paths)),
      ),
      NativeMenuItem(
        label: text.mlMenuEnqueue(2),
        enabled: paths.isNotEmpty,
        onSelected: () => unawaited(shell.addToPlaylist(paths)),
      ),
      ..._generateItems(paths),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: text.mlMenuRenamePlaylist,
        // In the list, where the library has one; else asked for in a dialog.
        onSelected: () => rename != null
            ? rename(id)
            : unawaited(shell.renamePlaylist(playlist)),
      ),
      NativeMenuItem(
        label: text.mlMenuRatePlaylist,
        children: shell.ratingItems([playlist.ratingKey]),
      ),
      NativeMenuItem(
        label: text.mlMenuDuplicatePlaylist,
        onSelected: () => unawaited(
          shell.savedPlaylists.duplicate(
            id,
            text.mlPlaylistCopyName(playlist.name),
          ),
        ),
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: text.mlMenuDeletePlaylist,
        onSelected: () {
          // Its rating goes with it: a new playlist may take its id.
          unawaited(shell.ratings.rate([playlist.ratingKey], 0));
          unawaited(shell.savedPlaylists.delete(id));
        },
      ),
    ];
  }
}
