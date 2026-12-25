import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_playlist/amped_playlist.dart";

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
/// way to ask for text. Both the desktop's shell and the phone's have one.
class BookmarkActions implements BookmarkMenuActions {
  BookmarkActions({
    required this.bookmarks,
    required this._sources,
    required this._player,
    required this._tagsOf,
    required this._openPaths,
    required this._localizations,
    required this._ask,
  });

  @override
  final Bookmarks bookmarks;
  final AppLocalizations Function() _localizations;
  final BookmarkPrompt _ask;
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
