import "dart:async";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart";

import "../player/player_state.dart";

/// Asks for a line of text. Null when cancelled, or when left empty unless
/// [allowEmpty].
typedef BookmarkPrompt = Future<String?> Function({
  required String title,
  required String message,
  required String value,
  bool allowEmpty,
});

/// What bookmarks ask of the app, which needs the player, the sources and a
/// way to ask for text and files. Both the desktop's shell and the phone's have one.
class BookmarkActions implements BookmarkMenuActions {
  BookmarkActions({
    required this.bookmarks,
    required this._sources,
    required this._player,
    required this._tagsOf,
    required this._openPaths,
    required this._localizations,
    required this._ask,
    required this._pickFile,
    required this._saveFile,
    required this._showMessage,
  });

  @override
  final Bookmarks bookmarks;
  final AppLocalizations Function() _localizations;
  final BookmarkPrompt _ask;

  /// Asks for a file of bookmarks and gives its path, null when cancelled.
  final Future<String?> Function() _pickFile;

  /// Asks where to put a file of [text], suggesting [name], and writes it.
  final Future<void> Function(String name, String text) _saveFile;
  final void Function(String message) _showMessage;
  final LibrarySourceManager _sources;
  final PlayerState _player;

  /// What the libraries and sources know of the item at a location.
  final TrackTags? Function(String location) _tagsOf;

  /// Plays the files in place of the playlist, or adds them to it.
  final Future<void> Function(List<String> paths, {required bool play})
  _openPaths;

  @override
  AppLocalizations get localizations => _localizations();

  @override
  Future<void> openBookmarks(List<int> ids, {required bool play}) =>
      open(ids, play: play);

  @override
  Future<void> renameBookmark(int id) async {
    final bookmark = bookmarks.byId(id);
    if (bookmark == null) return;
    final title = await _ask(
      title: localizations.bookmarkRenameTitle,
      message: localizations.bookmarkRenamePrompt,
      value: bookmark.title,
    );
    if (title != null) await bookmarks.edit(id, title: title);
  }

  @override
  Future<void> editBookmarkNote(int id) async {
    final bookmark = bookmarks.byId(id);
    if (bookmark == null) return;
    final note = await _ask(
      title: localizations.bookmarkNoteTitle,
      message: localizations.bookmarkNotePrompt,
      value: bookmark.note,
      allowEmpty: true,
    );
    if (note != null) await bookmarks.edit(id, note: note);
  }

  @override
  Future<void> newBookmarkFolder(
    BookmarkKind kind, [
    List<int> ids = const [],
  ]) async {
    final name = await _ask(
      title: localizations.bookmarkNewFolderTitle,
      message: localizations.bookmarkFolderPrompt,
      value: localizations.bookmarkNewFolderTitle,
    );
    if (name == null) return;
    final folder = await bookmarks.createFolder(kind, name);
    if (ids.isNotEmpty) await bookmarks.move(ids, folder);
  }

  @override
  Future<void> renameBookmarkFolder(int id) async {
    final folder = bookmarks.folderById(id);
    if (folder == null) return;
    final name = await _ask(
      title: localizations.bookmarkRenameFolderTitle,
      message: localizations.bookmarkFolderPrompt,
      value: folder.name,
    );
    if (name != null) await bookmarks.renameFolder(id, name);
  }

  /// Reads the bookmarks and moves those that wait for a source to it, now and
  /// whenever the sources change, until [dispose].
  Future<void> load() async {
    // The app may close before it gets here.
    if (_disposed) return;
    _sources
      ..removeListener(_rebind)
      ..addListener(_rebind);
    await bookmarks.load();
    if (_disposed) return;
    _bound = _servers();
    await bookmarks.rebind(_sources.remotes);
  }

  void dispose() {
    _disposed = true;
    _sources.removeListener(_rebind);
  }

  bool _disposed = false;

  /// The sources the bookmarks were last bound to. They also tell of what they
  /// read, which binds nothing.
  List<(String, RemoteSourceType, String)>? _bound;

  List<(String, RemoteSourceType, String)> _servers() => [
    for (final source in _sources.remotes)
      (source.id, source.type, source.server),
  ];

  void _rebind() {
    final servers = _servers();
    if (listEquals(servers, _bound)) return;
    _bound = servers;
    unawaited(bookmarks.rebind(_sources.remotes));
  }

  /// Adds the bookmarks of a file the user picks, and says how many were new.
  Future<void> importBookmarks() async {
    BookmarkFile? file;
    try {
      final path = await _pickFile();
      if (path == null) return;
      file = BookmarkFile.decode(await File(path).readAsString());
    } on Object catch (error) {
      Arcane.log(
        "Could not read the bookmark file",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "BookmarkActions",
      );
    }
    if (file == null) {
      _showMessage(localizations.bookmarkFileUnreadable);
      return;
    }
    final added = await bookmarks.importFile(file, _sources.remotes);
    _showMessage(localizations.bookmarksImported(added));
  }

  @override
  Future<void> exportBookmarks({BookmarkKind? kind, int? folderId}) async {
    final file = bookmarks.export(
      _sources.remotes,
      kind: kind,
      folderId: folderId,
    );
    if (file.bookmarks.isEmpty) return;
    final folder = folderId == null ? null : bookmarks.folderById(folderId);
    final name = (folder?.name ?? localizations.bookmarks).replaceAll(
      _notInFileNames,
      "_",
    );
    try {
      await _saveFile("$name.json", file.encode());
    } on Object catch (error) {
      Arcane.log(
        "Could not export the bookmarks",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "BookmarkActions",
      );
      _showMessage(localizations.bookmarkExportFailed);
    }
  }

  static final _notInFileNames = RegExp(r'[<>:"/\\|?*\x00-\x1f]');

  /// Bookmarks the items at [locations].
  Future<void> addItems(Iterable<String> locations) => bookmarks.add([
    for (final location in locations) _bookmarkOf(location),
  ]);

  /// Bookmarks the station at [location], which only its list has a name for.
  Future<void> addStation(String location, String name) =>
      bookmarks.add([_bookmarkOf(location, title: name)]);

  /// Bookmarks the playlist's current track.
  Future<void> addCurrent() async {
    final entry = _player.playlist.currentEntry;
    if (entry != null) await addItems([entry.location]);
  }

  /// Bookmarks the playlist's selection, or with none the current track.
  Future<void> addSelectedOrCurrent() async {
    final playlist = _player.playlist;
    if (playlist.selected.isEmpty) return addCurrent();
    await addItems([
      for (final index in playlist.selected.toList()..sort())
        playlist.entries[index].location,
    ]);
  }

  /// Whether there is a current track to bookmark.
  bool get canAddCurrent => _player.playlist.currentEntry != null;

  /// Whether what is playing, or paused, has a position to come back to: a
  /// live stream has no known length, so none.
  bool get canAddPosition {
    final entry = _player.playlist.currentEntry;
    return entry != null &&
        (_player.playing || _player.paused) &&
        _player.durationSec > 0;
  }

  /// Bookmarks the position playback is at.
  Future<void> addPosition() async {
    if (!canAddPosition) return;
    await bookmarks.add([
      _bookmarkOf(
        _player.playlist.currentEntry!.location,
        position: Duration(seconds: _player.elapsedSec),
      ),
    ]);
  }

  /// Plays the bookmarks [ids], the first from its position, or with [play]
  /// false adds their items to the playlist.
  Future<void> open(List<int> ids, {required bool play}) async {
    final asked = [for (final id in ids) ?bookmarks.byId(id)];
    if (asked.isEmpty) return;
    final first = asked.first;
    if (first.position case final position? when play) {
      _player.startNextAt(first.location, position);
    }
    await _openPaths([
      for (final bookmark in asked) bookmark.location,
    ], play: play);
  }

  Bookmark _bookmarkOf(
    String location, {
    Duration? position,
    String? title,
  }) {
    final tags = _tagsOf(location);
    PlaylistEntry? entry;
    for (final candidate in _player.playlist.entries) {
      if (candidate.location == location) {
        entry = candidate;
        break;
      }
    }
    final kept = Bookmarks.keptLocation(location);
    // An entry nothing was read of is titled with its whole address, or its
    // file's name, which is made again from the address that is kept.
    final listed = entry == null || entry.title == PlaylistEntry(location).title
        ? null
        : entry.title;
    return Bookmark(
      location: kept,
      title:
          title ??
          tags?.title ??
          entry?.trackTitle ??
          listed ??
          PlaylistEntry(kept).title,
      artist: tags?.artist ?? entry?.artist,
      duration: tags?.duration ?? entry?.duration,
      position: position,
      kind: bookmarkKindOf(_sources, location),
      added: DateTime.now(),
    );
  }
}
