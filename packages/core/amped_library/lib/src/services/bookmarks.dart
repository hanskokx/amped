import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";

import "../classes/bookmark.dart";
import "../files/media_files.dart";
import "library_source_manager.dart";

/// What a bookmark of [location] is listed as.
BookmarkKind bookmarkKindOf(LibrarySourceManager sources, String location) {
  if (sources.isBook(location)) return BookmarkKind.audiobook;
  if (sources.isPodcast(location)) return BookmarkKind.podcast;
  if (SourceLocation.isSource(location)) {
    return sources.isVideo(location) ? BookmarkKind.video : BookmarkKind.music;
  }
  final uri = Uri.tryParse(location);
  if (uri != null && (uri.isScheme("http") || uri.isScheme("https"))) {
    // The path alone: a query can follow the extension.
    return MediaFiles.isVideo(uri.path)
        ? BookmarkKind.video
        : BookmarkKind.radio;
  }
  return MediaFiles.isVideo(location) ? BookmarkKind.video : BookmarkKind.music;
}

/// The user's bookmarks and their folders. They are kept in the library's
/// database; while there is none, or when it fails, in memory only.
///
/// Changes are made one at a time, in the order asked for, so that two adds of
/// the same thing can't both find it missing.
class Bookmarks extends ArcaneService {
  Bookmarks(this._storeOf);

  /// The store, which may open after this does; null while there is none.
  final BookmarkStore? Function() _storeOf;

  List<Bookmark> _bookmarks = const [];
  List<BookmarkFolder> _folders = const [];
  bool _loaded = false;
  bool _asked = false;
  bool _disposed = false;

  /// For what the store didn't take, which has no id from it.
  int _memoryId = 0;

  Future<void> _last = Future.value();

  /// Whether [load] is done, or what the store holds was read before it: with
  /// no store, or one that fails, there is nothing more to wait for.
  bool get loaded => _loaded || _asked;

  /// Every bookmark, oldest first.
  List<Bookmark> get all => _bookmarks;

  /// The bookmarks of [kind], oldest first.
  List<Bookmark> of(BookmarkKind kind) => [
    for (final bookmark in _bookmarks)
      if (bookmark.kind == kind) bookmark,
  ];

  /// The folders of [kind], oldest first.
  List<BookmarkFolder> foldersOf(BookmarkKind kind) => [
    for (final folder in _folders)
      if (folder.kind == kind) folder,
  ];

  /// Whether there is a bookmark of [kind]; folders alone don't count.
  bool has(BookmarkKind kind) => _bookmarks.any((b) => b.kind == kind);

  /// The bookmarks of the item at [location]: that of the whole item first,
  /// then its positions in order.
  List<Bookmark> forLocation(String location) {
    final kept = keptLocation(location);
    int order(Bookmark bookmark) => bookmark.position?.inSeconds ?? -1;
    return _bookmarks.where((b) => b.location == kept).toList()
      ..sort((a, b) => order(a).compareTo(order(b)));
  }

  /// [location] as a bookmark keeps it: without the user name and password an
  /// address may hold. A network share is then signed in to with the saved
  /// login, or asks for one. A plain stream has neither, so a bookmark of one
  /// behind HTTP basic authentication will not play again.
  static String keptLocation(String location) {
    final uri = location.contains("://") ? Uri.tryParse(location) : null;
    if (uri == null || uri.userInfo.isEmpty) return location;
    return uri.replace(userInfo: "").toString();
  }

  Bookmark? byId(int id) {
    for (final bookmark in _bookmarks) {
      if (bookmark.id == id) return bookmark;
    }
    return null;
  }

  /// Reads what the store holds, once it is there.
  Future<void> load() => _inTurn(() async {
    if (loaded) return;
    _asked = true;
    _changed();
  });

  /// Keeps those of [bookmarks] that aren't kept yet: an item once per
  /// location, a position once per second of it.
  Future<void> add(Iterable<Bookmark> bookmarks) {
    final asked = bookmarks.toList();
    return _inTurn(() async {
      for (var bookmark in asked) {
        if (_bookmarks.any((b) => _isSame(b, bookmark))) continue;
        if (!_takes(bookmark.folderId, bookmark.kind)) {
          bookmark = bookmark.copyWith(folderId: () => null);
        }
        var id = --_memoryId;
        await _write("save the bookmark", (store) async {
          id = await store.addBookmark(_forStore(bookmark));
        });
        _keep(bookmark.withId(id));
        _changed();
      }
    });
  }

  /// Renames a bookmark or changes its note.
  Future<void> edit(int id, {String? title, String? note}) => _inTurn(() async {
    final bookmark = byId(id);
    if (bookmark == null) return;
    await _replace([bookmark.copyWith(title: title, note: note)]);
  });

  /// Moves bookmarks into the folder [folderId], or with null out of any.
  /// Those of another kind than the folder stay where they are.
  Future<void> move(Iterable<int> ids, int? folderId) {
    final asked = ids.toSet();
    return _inTurn(
      () => _replace([
        for (final bookmark in _bookmarks)
          if (asked.contains(bookmark.id) && _takes(folderId, bookmark.kind))
            bookmark.copyWith(folderId: () => folderId),
      ]),
    );
  }

  Future<void> remove(Iterable<int> ids) {
    final gone = ids.toSet();
    return _inTurn(() async {
      _bookmarks = List.unmodifiable(
        _bookmarks.where((b) => !gone.contains(b.id)),
      );
      _changed();
      await _write(
        "remove the bookmarks",
        (store) => store.removeBookmarks(gone.toList()),
      );
    });
  }

  /// Creates a folder of [kind] and gives its id.
  Future<int> createFolder(BookmarkKind kind, String name) async {
    var id = 0;
    await _inTurn(() async {
      id = --_memoryId;
      await _write("save the bookmark folder", (store) async {
        id = await store.addBookmarkFolder(name, kind);
      });
      _folders = List.unmodifiable([
        ..._folders,
        BookmarkFolder(id, name, kind),
      ]);
      _changed();
    });
    return id;
  }

  BookmarkFolder? folderById(int id) {
    for (final folder in _folders) {
      if (folder.id == id) return folder;
    }
    return null;
  }

  Future<void> renameFolder(int id, String name) => _inTurn(() async {
    _folders = List.unmodifiable([
      for (final folder in _folders)
        folder.id == id ? BookmarkFolder(id, name, folder.kind) : folder,
    ]);
    _changed();
    await _write(
      "rename the bookmark folder",
      (store) => store.renameBookmarkFolder(id, name),
    );
  });

  /// Removes a folder; its bookmarks stay, outside any folder.
  Future<void> removeFolder(int id) => _inTurn(() async {
    _folders = List.unmodifiable(_folders.where((f) => f.id != id));
    _bookmarks = List.unmodifiable([
      for (final bookmark in _bookmarks)
        bookmark.folderId == id
            ? bookmark.copyWith(folderId: () => null)
            : bookmark,
    ]);
    _changed();
    await _write(
      "remove the bookmark folder",
      (store) => store.removeBookmarkFolder(id),
    );
  });

  /// Runs [change] after those asked for before it, on what the store holds.
  Future<void> _inTurn(Future<void> Function() change) {
    final done = _last.then((_) async {
      await _read();
      await change();
    });
    // A change that fails must not stop those after it.
    _last = done.catchError((Object _) {});
    return done;
  }

  Future<void> _read() async {
    final store = _storeOf();
    if (_loaded || store == null) return;
    try {
      final shelf = await store.bookmarks();
      // What was made before the store opened stays.
      final bookmarks = _bookmarks;
      final folders = _folders;
      _bookmarks = List.unmodifiable(shelf.bookmarks);
      // After a read that failed, the store may hold a folder made since.
      final read = {for (final folder in shelf.folders) folder.id};
      _folders = List.unmodifiable([
        ...shelf.folders,
        ...folders.where((f) => !read.contains(f.id)),
      ]);
      for (final bookmark in bookmarks) {
        if (!_bookmarks.any((b) => _isSame(b, bookmark))) _keep(bookmark);
      }
      _loaded = true;
      _changed();
    } on Object catch (error) {
      _log("read the bookmarks", error);
    }
  }

  /// Puts [bookmark] after those that are not newer.
  void _keep(Bookmark bookmark) {
    final at = _bookmarks.indexWhere((b) => b.added.isAfter(bookmark.added));
    _bookmarks = List.unmodifiable(
      [..._bookmarks]..insert(at < 0 ? _bookmarks.length : at, bookmark),
    );
  }

  Future<void> _replace(List<Bookmark> changed) async {
    if (changed.isEmpty) return;
    final byId = {for (final bookmark in changed) bookmark.id: bookmark};
    _bookmarks = List.unmodifiable([
      for (final bookmark in _bookmarks) byId[bookmark.id] ?? bookmark,
    ]);
    _changed();
    for (final bookmark in changed) {
      await _write(
        "change the bookmark",
        (store) => store.updateBookmark(_forStore(bookmark)),
      );
    }
  }

  /// [bookmark] as the store is told of it: a folder it didn't take is not
  /// one it can name.
  Bookmark _forStore(Bookmark bookmark) => (bookmark.folderId ?? 0) < 0
      ? bookmark.copyWith(folderId: () => null)
      : bookmark;

  bool _isSame(Bookmark a, Bookmark b) =>
      a.location == b.location &&
      a.position?.inSeconds == b.position?.inSeconds;

  bool _takes(int? folderId, BookmarkKind kind) =>
      folderId == null ||
      _folders.any((f) => f.id == folderId && f.kind == kind);

  Future<void> _write(
    String what,
    Future<void> Function(BookmarkStore store) write,
  ) async {
    try {
      if (_storeOf() case final store?) await write(store);
    } on Object catch (error) {
      _log(what, error);
    }
  }

  void _log(String what, Object error) => Arcane.log(
    "Could not $what",
    metadata: {"error": "$error"},
    level: Level.warning,
    module: "Bookmarks",
  );

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
