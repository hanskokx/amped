import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";

import "amped_shell.dart";

/// What the Media Library's menus ask of the app, answered by the shell.
class ShellLibraryMenuActions implements LibraryMenuActions {
  ShellLibraryMenuActions(this._shell);

  final AmpedShell _shell;

  @override
  AppLocalizations get localizations => _shell.localizations;
  @override
  LibrarySourceManager get sources => _shell.sources;
  @override
  MediaLibrary get library => _shell.library;
  @override
  Ratings get ratings => _shell.ratings;
  @override
  SavedPlaylists get savedPlaylists => _shell.savedPlaylists;
  @override
  Bookmarks get bookmarks => _shell.bookmarks;

  @override
  Future<void> bookmarkPaths(List<String> paths) =>
      _shell.bookmarkActions.addItems(paths);
  @override
  Future<void> openBookmarks(List<int> ids, {required bool play}) =>
      _shell.bookmarkActions.open(ids, play: play);
  @override
  Future<void> renameBookmark(int id) =>
      _shell.bookmarkActions.renameBookmark(id);
  @override
  Future<void> editBookmarkNote(int id) =>
      _shell.bookmarkActions.editBookmarkNote(id);
  @override
  Future<void> newBookmarkFolder(
    BookmarkKind kind, [
    List<int> ids = const [],
  ]) => _shell.bookmarkActions.newBookmarkFolder(kind, ids);
  @override
  Future<void> renameBookmarkFolder(int id) =>
      _shell.bookmarkActions.renameBookmarkFolder(id);
  @override
  Future<void> exportBookmarks({BookmarkKind? kind, int? folderId}) =>
      _shell.bookmarkActions.exportBookmarks(kind: kind, folderId: folderId);

  @override
  int playsOf(String location) => _shell.playStats.playsOf(location);

  @override
  Future<void> openPaths(List<String> paths, {required bool play}) =>
      _shell.files.openPaths(paths, play: play);
  @override
  void revealPaths(List<String> paths) => _shell.files.revealPaths(paths);
  @override
  void showEditMetadata(List<String> paths) =>
      _shell.requests.showEditMetadataFor(paths);
  @override
  void showFileInfo(List<String> paths) => _shell.requests.showFileInfo(paths);
  @override
  void showCollectionInfo(SourceCollection collection) =>
      _shell.requests.showCollectionInfo(collection);

  @override
  void editSource(RemoteSourceConfig source) => _shell.editSource(source);
  @override
  void addSource(LibrarySourceKind kind) => _shell.addSource(kind);
  @override
  void unsubscribeServerPodcast(ServerPodcast podcast) =>
      _shell.requests.showUnsubscribe(podcast);

  @override
  Future<void> removeSource(RemoteSourceConfig source) async {
    final confirmed = await _shell.requests.promptRemoveSource(
      question: removeConfirmation(localizations, sources, source),
    );
    if (confirmed) await sources.remove(source.id);
  }

  @override
  bool artworkShown(LibraryArtworkKind kind) => switch (kind) {
    LibraryArtworkKind.music => _shell.libraryViewSettings.albumArtwork,
    LibraryArtworkKind.books => _shell.libraryViewSettings.bookArtwork,
    LibraryArtworkKind.podcasts => _shell.libraryViewSettings.podcastArtwork,
  };

  @override
  void toggleArtwork(LibraryArtworkKind kind) => setPanelArtwork(switch (kind) {
    LibraryArtworkKind.music => PanelKeys.musicTracks,
    LibraryArtworkKind.books => PanelKeys.bookParts,
    LibraryArtworkKind.podcasts => PanelKeys.podcastEpisodes,
  }, !artworkShown(kind));

  @override
  void setPanelArtwork(String panel, bool shown) =>
      _shell.changeLibraryViewSettings(
        (settings) => settings.withArtworkShown(panel, shown),
      );

  @override
  Future<void> addToSavedPlaylist(int? id, List<String> paths) =>
      _shell.libraryActions.addToSavedPlaylist(id, paths);
  @override
  Future<void> openSavedPlaylist(int id, {required bool play}) =>
      _shell.libraryActions.openSavedPlaylist(id, play: play);
  @override
  Future<void> renameSavedPlaylist(int id) =>
      _shell.libraryActions.renameSavedPlaylist(id);
  @override
  Future<void> duplicateSavedPlaylist(int id) =>
      _shell.libraryActions.duplicateSavedPlaylist(id);
  @override
  Future<void> exportSavedPlaylist(int id) =>
      _shell.libraryActions.exportSavedPlaylist(id);
  @override
  Future<void> deleteSavedPlaylist(int id) =>
      _shell.libraryActions.deleteSavedPlaylist(id);
}
