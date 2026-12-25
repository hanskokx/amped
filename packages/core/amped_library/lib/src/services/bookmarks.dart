import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";

import "../classes/bookmark.dart";
import "../files/media_files.dart";
import "library_source_manager.dart";

/// What a bookmark of [location] is listed as. An item its source has not read
/// yet is guessed at; [Bookmarks] corrects it once the source has.
BookmarkKind bookmarkKindOf(LibrarySourceManager sources, String location) {
  if (sources.isBook(location)) return BookmarkKind.audiobook;
  if (sources.isPodcast(location)) return BookmarkKind.podcast;
  if (SourceLocation.isSource(location)) {
    return _readKindOf(sources, location) ??
        (MediaFiles.isVideo(location)
            ? BookmarkKind.video
            : BookmarkKind.music);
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

/// What the source of [location] has read it to be; null when it has not read
/// it, and for what is not a source's.
BookmarkKind? _readKindOf(LibrarySourceManager sources, String location) {
  if (!SourceLocation.isSource(location)) return null;
  if (sources.isBook(location)) return BookmarkKind.audiobook;
  if (sources.isVideo(location)) return BookmarkKind.video;
  if (sources.itemOf(location) == null) return null;
  return sources.isPodcast(location)
      ? BookmarkKind.podcast
      : BookmarkKind.music;
}

/// The user's bookmarks and their folders. They are kept in the library's
/// database; while there is none, or when it fails, in memory only.
///
/// Changes are made one at a time, in the order asked for, so that two adds of
/// the same thing can't both find it missing.
class Bookmarks extends ArcaneService {
  Bookmarks(this._storeOf, {this._sources, this._relocation}) {
    _sources?.addListener(_correctKinds);
  }

  /// The store, which may open after this does; null while there is none.
  final BookmarkStore? Function() _storeOf;

  /// Corrects the kinds of bookmarks as it reads what they are of.
  final LibrarySourceManager? _sources;

  /// Gives what turns a location the store holds into where the item is now,
  /// for a system that moves the app's files.
  final Future<String Function(String location)> Function()? _relocation;

  List<Bookmark> _bookmarks = const [];
  List<BookmarkFolder> _folders = const [];
  bool _loaded = false;
  bool _asked = false;
  bool _disposed = false;

  /// For what the store didn't take, which has no id from it.
  int _memoryId = 0;

  /// The store's ids for what it took later, by the id it had until then: a
  /// view may still ask by that.
  final Map<int, int> _taken = {};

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
    id = _idNow(id);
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
        bookmark = _inFolderNow(bookmark);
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
    return _inTurn(() async {
      final picked = asked.map(_idNow).toSet();
      final folder = folderId == null ? null : _idNow(folderId);
      await _replace([
        for (final bookmark in _bookmarks)
          if (picked.contains(bookmark.id) && _takes(folder, bookmark.kind))
            bookmark.copyWith(folderId: () => folder),
      ]);
    });
  }

  Future<void> remove(Iterable<int> ids) {
    final asked = ids.toSet();
    return _inTurn(() async {
      final gone = asked.map(_idNow).toSet();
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

  int _idNow(int id) => _taken[id] ?? id;

  BookmarkFolder? folderById(int id) {
    id = _idNow(id);
    for (final folder in _folders) {
      if (folder.id == id) return folder;
    }
    return null;
  }

  Future<void> renameFolder(int id, String name) => _inTurn(() async {
    id = _idNow(id);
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
    id = _idNow(id);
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
      final stored = await _relocated(shelf.bookmarks);
      // What was made before the store opened stays, and is written to it.
      await _giveFolders();
      final read = {for (final folder in shelf.folders) folder.id};
      _folders = List.unmodifiable([
        ...shelf.folders,
        // After a read that failed, the store may hold a folder made since.
        ..._folders.where((f) => !read.contains(f.id)),
      ]);
      final made = _bookmarks;
      _bookmarks = List.unmodifiable(stored);
      for (final bookmark in made) {
        await _give(_inFolderNow(bookmark));
      }
      _loaded = true;
      _changed();
    } on Object catch (error) {
      _log("read the bookmarks", error);
      return;
    }
    await _replace(_misjudged());
  }

  /// [bookmarks] with their items where they are now.
  Future<List<Bookmark>> _relocated(List<Bookmark> bookmarks) async {
    if (_relocation == null || bookmarks.isEmpty) return bookmarks;
    try {
      final now = await _relocation();
      return [
        for (final bookmark in bookmarks)
          bookmark.copyWith(location: now(bookmark.location)),
      ];
    } on Object catch (error) {
      _log("look for the bookmarked files", error);
      return bookmarks;
    }
  }

  /// Writes the folders made in memory to the store and takes its ids.
  Future<void> _giveFolders() async {
    final folders = <BookmarkFolder>[];
    for (var folder in _folders) {
      if (folder.id < 0) {
        await _write("save the bookmark folder", (store) async {
          final id = await store.addBookmarkFolder(folder.name, folder.kind);
          _taken[folder.id] = id;
          folder = BookmarkFolder(id, folder.name, folder.kind);
        });
      }
      folders.add(folder);
    }
    _folders = List.unmodifiable(folders);
  }

  /// Lists [bookmark], made before the store was read, unless the store has
  /// the same, and writes it there if it was made in memory.
  Future<void> _give(Bookmark bookmark) async {
    for (final kept in _bookmarks) {
      if (!_isSame(kept, bookmark)) continue;
      if (bookmark.id < 0) _taken[bookmark.id] = kept.id;
      return;
    }
    var id = bookmark.id;
    if (id < 0) {
      await _write("save the bookmark", (store) async {
        id = await store.addBookmark(_forStore(bookmark));
        _taken[bookmark.id] = id;
      });
    }
    _keep(bookmark.withId(id));
  }

  /// [bookmark] in its folder by the id that has now.
  Bookmark _inFolderNow(Bookmark bookmark) => switch (bookmark.folderId) {
    final id? when _taken.containsKey(id) => bookmark.copyWith(
      folderId: () => _taken[id],
    ),
    _ => bookmark,
  };

  /// The bookmarks whose source has read them to be of another kind than they
  /// are listed as, corrected: out of their folder, which is of the old kind.
  List<Bookmark> _misjudged() => [
    if (_sources case final sources?)
      for (final bookmark in _bookmarks)
        if (_readKindOf(sources, bookmark.location) case final kind?
            when kind != bookmark.kind)
          bookmark.copyWith(kind: kind, folderId: () => null),
  ];

  void _correctKinds() {
    if (_misjudged().isEmpty) return;
    unawaited(_inTurn(() => _replace(_misjudged())));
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
    _sources?.removeListener(_correctKinds);
    super.dispose();
  }
}
