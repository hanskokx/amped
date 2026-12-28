import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";

import "../classes/bookmark.dart";
import "../classes/bookmark_file.dart";
import "../classes/bookmark_reconcile.dart";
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

/// What tells one bookmark from another: its address, or the item id with the
/// origin of its source, and the second in it.
typedef _Key = (String? origin, String address, int? second);

/// Sources' origins, and their addresses with any secret, by their ids.
typedef _Origins = Map<String, ({String origin, String address})>;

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

  /// Told of the sources of which bookmarks of positions were added, changed
  /// or removed here, but not of what [applySync] does.
  void Function(Set<String> sourceIds)? onPositionsChanged;

  List<Bookmark> _bookmarks = const [];
  List<BookmarkFolder> _folders = const [];
  bool _loaded = false;
  bool _asked = false;
  bool _disposed = false;

  /// The ids of the bookmarks of which the store didn't take the last change.
  final Set<int> _unstored = {};

  /// For what the store didn't take, which has no id from it.
  int _memoryId = 0;

  /// The store's ids for what it took later, by the id it had until then: a
  /// view may still ask by that.
  final Map<int, int> _taken = {};

  Future<void> _last = Future.value();

  /// Whether [load] is done, or what the store holds was read before it: with
  /// no store, or one that fails, there is nothing more to wait for.
  bool get loaded => _loaded || _asked;

  /// Whether what the store holds was read.
  bool get isStored => _loaded;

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
    final added = <Bookmark>[];
    return _inTurn(() async {
      for (var bookmark in asked) {
        bookmark = _inFolderNow(bookmark);
        if (_bookmarks.any((b) => _isSame(b, bookmark))) continue;
        if (!_takes(bookmark.folderId, bookmark.kind)) {
          bookmark = bookmark.copyWith(folderId: () => null);
        }
        await _addNew(bookmark);
        added.add(bookmark);
        _changed();
      }
      _tell(added);
    });
  }

  /// Keeps [bookmark], also when the store doesn't take it, unless it
  /// [mustBeStored]. Says whether the store did.
  Future<bool> _addNew(Bookmark bookmark, {bool mustBeStored = false}) async {
    var id = --_memoryId;
    final stored = await _write("save the bookmark", (store) async {
      id = await store.addBookmark(_forStore(bookmark));
    });
    if (stored || !mustBeStored) _keep(bookmark.withId(id));
    return stored;
  }

  /// Tells of the sources of [changed]. One that waits for its source, or
  /// stays on this device, is nothing to a server.
  void _tell(Iterable<Bookmark> changed) {
    final ids = {
      for (final bookmark in changed)
        if (bookmark.position != null &&
            bookmark.origin == null &&
            !bookmark.isHeld)
          ?SourceLocation.parse(bookmark.location)?.sourceId,
    };
    if (ids.isNotEmpty && !_disposed) onPositionsChanged?.call(ids);
  }

  /// Reads what the store holds, unless that is done, and says whether it is.
  Future<bool> readStore() async {
    await _inTurn(() async {});
    return _loaded;
  }

  /// Does what [decide] says is to be done here to sync the source [sourceId],
  /// given every bookmark and what is still to be removed on servers, and
  /// gives it back: the rest is the server's. [owner] is whose bookmarks they
  /// are there. [complete] fills in a bookmark that only the server had.
  ///
  /// The plan it gives lacks the bookmarks to send of an item of which
  /// something could not be stored here, as sending one can cost the server
  /// what it had.
  ///
  /// Gives null, with nothing done, when the store was not read or the source
  /// [isStale]. Throws when the store can't say what was removed.
  Future<SyncPlan?> applySync(
    SyncPlan Function(List<Bookmark> local, List<BookmarkRemoval> removals)
    decide, {
    required String sourceId,
    required String owner,
    required Bookmark Function(Bookmark bookmark) complete,
    required bool Function() isStale,
  }) async {
    SyncPlan? applied;
    await _inTurn(() async {
      final store = _storeOf();
      if (!_loaded || store == null) return;
      final removals = await store.removals();
      await _storeRest();
      if (isStale()) return;
      final plan = decide(_bookmarks, removals);
      final held = plan.unlink.toSet();
      await _replace([
        for (final bookmark in _bookmarks)
          if (held.contains(bookmark.id))
            bookmark.copyWith(
              remoteKey: () => Bookmark.heldKey,
              remoteOwner: () => owner,
            ),
        ...plan.updateLocal,
      ]);
      if (plan.removeLocal.isNotEmpty) await _drop(plan.removeLocal.toSet());
      final unsaved = <String>{};
      for (final bookmark in plan.addLocal) {
        // One that isn't stored is still the server's alone.
        if (!await _addNew(complete(bookmark), mustBeStored: true)) {
          unsaved.add(bookmark.location);
        }
      }
      if (plan.addLocal.isNotEmpty) _changed();
      for (final key in plan.settled) {
        await _clearRemoval(BookmarkRemoval(sourceId, key, owner: owner));
      }
      applied = plan.withoutPushesOf({
        ...unsaved,
        for (final bookmark in _bookmarks)
          if (!_isStored(bookmark)) bookmark.location,
      });
    });
    return applied;
  }

  /// Links [sent] to what the server made of it, [there]. Gives false when it
  /// was removed meanwhile, which is then still to be done on the server. A
  /// change made meanwhile is still to be sent.
  Future<bool> pushed(
    Bookmark sent,
    BookmarkRemoval there, {
    required bool Function() isStale,
  }) async {
    var kept = true;
    await _inTurn(() async {
      if (isStale()) return;
      final bookmark = byId(sent.id);
      if (bookmark == null) {
        kept = false;
        await _addRemoval(there);
        return;
      }
      await _replace([
        bookmark.copyWith(
          remoteKey: () => there.key,
          remoteOwner: () => there.owner,
          dirty: bookmark.title != sent.title || bookmark.note != sent.note,
        ),
      ]);
    });
    return kept;
  }

  /// Forgets [removal], which was done on the server.
  Future<void> removalSent(BookmarkRemoval removal) =>
      _inTurn(() => _clearRemoval(removal));

  /// Forgets what was synced of the source [sourceId], and what is still to be
  /// removed on its server. No bookmark is removed, and an edit is still to be
  /// sent.
  Future<void> forgetSync(String sourceId) => _inTurn(() async {
    await _replace([
      for (final bookmark in _bookmarks)
        if (bookmark.remoteKey != null &&
            SourceLocation.parse(bookmark.location)?.sourceId == sourceId)
          bookmark.copyWith(remoteKey: () => null, remoteOwner: () => null),
    ]);
    await _write("forget the removed bookmarks", (store) async {
      for (final removal in await store.removals()) {
        if (removal.sourceId == sourceId) await store.clearRemoval(removal);
      }
    });
  });

  Future<void> _addRemoval(BookmarkRemoval removal) => _write(
    "note the removed bookmark",
    (store) => store.addRemoval(removal),
  );

  Future<void> _clearRemoval(BookmarkRemoval removal) => _write(
    "forget the removed bookmark",
    (store) => store.clearRemoval(removal),
  );

  /// The bookmarks to write to a file: all of them, or those of one [kind] or
  /// of the folder [folderId], with what tells another device which of
  /// [sources] they are of.
  BookmarkFile export(
    List<RemoteSourceConfig> sources, {
    BookmarkKind? kind,
    int? folderId,
  }) {
    final folder = folderId == null ? null : _idNow(folderId);
    final picked = [
      for (final bookmark in _bookmarks)
        if ((kind == null || bookmark.kind == kind) &&
            (folder == null || bookmark.folderId == folder))
          bookmark,
    ];
    final used = {
      for (final bookmark in picked)
        ?SourceLocation.parse(bookmark.location)?.sourceId,
    };
    return BookmarkFile(
      sources: {
        for (final source in sources)
          if (used.contains(source.id)) source.id: _refOf(source),
      },
      folders: [
        for (final one in _folders)
          if ((kind == null || one.kind == kind) &&
              (folder == null || one.id == folder))
            one,
      ],
      bookmarks: picked,
    );
  }

  /// Keeps those bookmarks of [file] that aren't kept yet, each at the one of
  /// [sources] on the server it is of; without one it waits for [rebind].
  /// What is kept already stays as it is. Gives how many were added.
  Future<int> importFile(
    BookmarkFile file,
    List<RemoteSourceConfig> sources,
  ) async {
    final added = <Bookmark>[];
    await _inTurn(() async {
      // Else what waits for a source that is here now is taken for another.
      await _rebind(sources);
      final origins = _originsOf(sources);
      final folders = {for (final folder in file.folders) folder.id: folder};
      final kept = {for (final bookmark in _bookmarks) ..._keysOf(bookmark)};
      for (final read in await _relocated(file.bookmarks)) {
        final id = SourceLocation.parse(read.location)?.sourceId;
        final bookmark = _judged(
          _bound(
            read.copyWith(
              location: keptLocation(read.location),
              origin: () =>
                  id == null ? null : file.sources[id]?.origin ?? read.origin,
            ),
            origins,
          ),
        );
        final keys = _keysOf(bookmark);
        if (keys.any(kept.contains)) continue;
        kept.addAll(keys);
        final folder = folders[bookmark.folderId];
        final folderId = folder == null || folder.kind != bookmark.kind
            ? null
            : await _folderNamed(folder.name, folder.kind);
        await _addNew(bookmark.copyWith(folderId: () => folderId));
        added.add(bookmark);
      }
      if (added.isNotEmpty) _changed();
      _tell(added);
    });
    return added.length;
  }

  /// Moves the bookmarks that wait for a source to the one of [sources] on
  /// their server. One that is bookmarked there already is dropped, and what
  /// that one lacks of its title, note and folder is taken from it.
  Future<void> rebind(List<RemoteSourceConfig> sources) =>
      _inTurn(() => _rebind(sources));

  Future<void> _rebind(List<RemoteSourceConfig> sources) async {
    final origins = _originsOf(sources);
    final moved = <Bookmark>[];
    final kept = <(String, int?), Bookmark>{};
    for (final bookmark in _bookmarks) {
      final bound = _bound(bookmark, origins);
      final id = SourceLocation.parse(bookmark.location)?.sourceId;
      // Where the id names a source, that is the one it is of.
      if (bookmark.origin == null ||
          bound.origin != null ||
          (origins.containsKey(id) && origins[id]!.origin != bookmark.origin)) {
        kept[_placeOf(bookmark)] = bookmark;
      } else {
        moved.add(_judged(bound));
      }
    }
    if (moved.isEmpty) return;
    final changed = <int, Bookmark>{};
    final gone = <int>{};
    for (final bookmark in moved) {
      final place = _placeOf(bookmark);
      final there = kept[place];
      if (there != null) gone.add(bookmark.id);
      final left = there == null ? bookmark : _completed(there, bookmark);
      if (identical(left, there)) continue;
      kept[place] = left;
      changed[left.id] = left;
    }
    await _replace(changed.values.toList());
    if (gone.isNotEmpty) await _drop(gone);
    _tell(changed.values);
  }

  /// What there is one bookmark of. Unlike [_keysOf] it tells apart addresses
  /// that differ only in a secret.
  static (String, int?) _placeOf(Bookmark bookmark) =>
      (bookmark.location, bookmark.position?.inSeconds);

  /// [bookmark] with the title, note and folder of [other], of the same item,
  /// where it has none of its own.
  Bookmark _completed(Bookmark bookmark, Bookmark other) {
    final titled = !_isTitled(bookmark) && _isTitled(other);
    final noted = bookmark.note.isEmpty && other.note.isNotEmpty;
    final filed =
        bookmark.folderId == null &&
        other.folderId != null &&
        _takes(other.folderId, bookmark.kind);
    return !titled && !noted && !filed
        ? bookmark
        : _retold(
            bookmark,
            title: titled ? other.title : null,
            note: noted ? other.note : null,
          ).copyWith(folderId: filed ? () => other.folderId : null);
  }

  /// Whether the title of [bookmark] is more than what it gets by itself: its
  /// address, or the title its source has read.
  bool _isTitled(Bookmark bookmark) {
    final Bookmark(:title, :location) = bookmark;
    return title.trim().isNotEmpty &&
        !SourceLocation.isSource(title) &&
        title != _sources?.itemOf(location)?.title;
  }

  static BookmarkSourceRef _refOf(RemoteSourceConfig source) =>
      BookmarkSourceRef(type: source.type.name, server: source.server);

  /// The origins of [sources] by their ids, in their order, each with its
  /// whole address.
  static _Origins _originsOf(List<RemoteSourceConfig> sources) => {
    for (final source in sources)
      if (_refOf(source) case final ref)
        source.id: (origin: ref.origin, address: ref.fullAddress),
  };

  /// [bookmark] at the source of its origin, waiting no more; as it is when
  /// none of [origins] is that. Of two on one server it is the one it names,
  /// else the first. Of two that only a secret in their addresses tells apart,
  /// as two private feeds, neither is known to be the one.
  static Bookmark _bound(Bookmark bookmark, _Origins origins) {
    final origin = bookmark.origin;
    final item = SourceLocation.parse(bookmark.location);
    if (origin == null || item == null) return bookmark;
    if (origins[item.sourceId]?.origin == origin) {
      return bookmark.copyWith(origin: () => null);
    }
    final matching = [
      for (final MapEntry(key: id, value: source) in origins.entries)
        if (source.origin == origin) (id: id, address: source.address),
    ];
    if ({for (final source in matching) source.address}.length != 1) {
      return bookmark;
    }
    return bookmark.copyWith(
      location: SourceLocation.build(matching.first.id, item.itemId),
      origin: () => null,
    );
  }

  /// What a bookmark of a file is told from the others by. Its address has
  /// lost its tokens there, and while it waits for a source, the id in it is
  /// any device's.
  static Set<_Key> _keysOf(Bookmark bookmark) {
    final second = bookmark.position?.inSeconds;
    final item = SourceLocation.parse(bookmark.location);
    return {
      (null, withoutSecrets(bookmark.location), second),
      if (bookmark.origin case final origin? when item != null)
        (origin, withoutSecrets(item.itemId), second),
    };
  }

  /// The id of the folder of [kind] called [name], made if there is none.
  Future<int> _folderNamed(String name, BookmarkKind kind) async {
    for (final folder in _folders) {
      if (folder.kind == kind && folder.name == name) return folder.id;
    }
    return _addFolder(name, kind);
  }

  /// Renames a bookmark or changes its note.
  Future<void> edit(int id, {String? title, String? note}) => _inTurn(() async {
    final bookmark = byId(id);
    if (bookmark == null) return;
    await _replace([_retold(bookmark, title: title, note: note)]);
    _tell([bookmark]);
  });

  /// [bookmark] with another title or note, which its server is still to be
  /// told of, should it have or get the bookmark.
  static Bookmark _retold(Bookmark bookmark, {String? title, String? note}) {
    final told = bookmark.copyWith(title: title, note: note);
    final changed = told.title != bookmark.title || told.note != bookmark.note;
    return changed &&
            bookmark.position != null &&
            SourceLocation.isSource(bookmark.location)
        ? told.copyWith(dirty: true)
        : told;
  }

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
      final removed = [
        for (final bookmark in _bookmarks)
          if (gone.contains(bookmark.id)) bookmark,
      ];
      // Before the bookmarks themselves: a removal that is lost lets the
      // server give the bookmark back.
      for (final bookmark in removed) {
        if (_removalOf(bookmark) case final removal?) {
          await _addRemoval(removal);
        }
      }
      await _drop(gone);
      _tell(removed);
    });
  }

  /// What removes [bookmark] on its server too; null when that doesn't have it.
  static BookmarkRemoval? _removalOf(Bookmark bookmark) {
    final id = SourceLocation.parse(bookmark.location)?.sourceId;
    return id == null || !bookmark.isLinked
        ? null
        : BookmarkRemoval(
            id,
            bookmark.remoteKey!,
            owner: bookmark.remoteOwner ?? "",
          );
  }

  Future<void> _drop(Set<int> gone) async {
    _bookmarks = List.unmodifiable(
      _bookmarks.where((b) => !gone.contains(b.id)),
    );
    _changed();
    await _write(
      "remove the bookmarks",
      (store) => store.removeBookmarks(gone.toList()),
    );
  }

  /// Creates a folder of [kind] and gives its id.
  Future<int> createFolder(BookmarkKind kind, String name) async {
    var id = 0;
    await _inTurn(() async {
      id = await _addFolder(name, kind);
      _changed();
    });
    return id;
  }

  Future<int> _addFolder(String name, BookmarkKind kind) async {
    var id = --_memoryId;
    await _write("save the bookmark folder", (store) async {
      id = await store.addBookmarkFolder(name, kind);
    });
    _folders = List.unmodifiable([..._folders, BookmarkFolder(id, name, kind)]);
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
      // Put together aside, so that what was made stays listed meanwhile.
      final merged = [...stored];
      final taken = <int, int>{};
      for (final bookmark in _bookmarks) {
        await _give(_inFolderNow(bookmark), merged, taken);
      }
      _taken.addAll(taken);
      _bookmarks = List.unmodifiable(merged);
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

  /// Adds [bookmark], made before the store was read, to [listed], unless it
  /// has the same, and writes it to the store if it was made in memory. The
  /// id it gets there is noted in [taken].
  Future<void> _give(
    Bookmark bookmark,
    List<Bookmark> listed,
    Map<int, int> taken,
  ) async {
    for (final kept in listed) {
      if (!_isSame(kept, bookmark)) continue;
      if (bookmark.id < 0) taken[bookmark.id] = kept.id;
      return;
    }
    var id = bookmark.id;
    if (id < 0) {
      await _write("save the bookmark", (store) async {
        id = await store.addBookmark(_forStore(bookmark));
        taken[bookmark.id] = id;
      });
    }
    _insert(listed, bookmark.withId(id));
  }

  /// [bookmark] in its folder by the id that has now.
  Bookmark _inFolderNow(Bookmark bookmark) => switch (bookmark.folderId) {
    final id? when _taken.containsKey(id) => bookmark.copyWith(
      folderId: () => _taken[id],
    ),
    _ => bookmark,
  };

  /// The bookmarks whose source has read them to be of another kind than they
  /// are listed as, corrected.
  List<Bookmark> _misjudged() => [
    for (final bookmark in _bookmarks)
      if (_judged(bookmark) case final judged when !identical(judged, bookmark))
        judged,
  ];

  /// [bookmark] as the kind its source has read it to be: when that is
  /// another, out of its folder, which is of the old kind.
  Bookmark _judged(Bookmark bookmark) {
    final kind = switch (_sources) {
      final sources? => _readKindOf(sources, bookmark.location),
      null => null,
    };
    return kind == null || kind == bookmark.kind
        ? bookmark
        : bookmark.copyWith(kind: kind, folderId: () => null);
  }

  void _correctKinds() {
    if (_misjudged().isEmpty) return;
    unawaited(_inTurn(() => _replace(_misjudged())));
  }

  /// Puts [bookmark] after those that are not newer.
  void _keep(Bookmark bookmark) {
    final listed = [..._bookmarks];
    _insert(listed, bookmark);
    _bookmarks = List.unmodifiable(listed);
  }

  static void _insert(List<Bookmark> listed, Bookmark bookmark) {
    final at = listed.indexWhere((b) => b.added.isAfter(bookmark.added));
    listed.insert(at < 0 ? listed.length : at, bookmark);
  }

  /// Puts [changed] in place of the bookmarks of their ids.
  Future<void> _replace(List<Bookmark> changed) async {
    if (changed.isEmpty) return;
    final byId = {for (final bookmark in changed) bookmark.id: bookmark};
    _bookmarks = List.unmodifiable([
      for (final bookmark in _bookmarks) byId[bookmark.id] ?? bookmark,
    ]);
    _changed();
    for (final bookmark in changed) {
      await _storeChange(bookmark);
    }
  }

  Future<void> _storeChange(Bookmark bookmark) async {
    final stored = await _write(
      "change the bookmark",
      (store) => store.updateBookmark(_forStore(bookmark)),
    );
    stored ? _unstored.remove(bookmark.id) : _unstored.add(bookmark.id);
  }

  bool _isStored(Bookmark bookmark) =>
      bookmark.id > 0 && !_unstored.contains(bookmark.id);

  /// Gives the store once more what it didn't take.
  Future<void> _storeRest() async {
    for (final bookmark in _bookmarks) {
      if (_isStored(bookmark)) continue;
      if (bookmark.id > 0) {
        await _storeChange(bookmark);
        continue;
      }
      await _write("save the bookmark", (store) async {
        final id = await store.addBookmark(_forStore(bookmark));
        _taken[bookmark.id] = id;
        _bookmarks = List.unmodifiable([
          for (final one in _bookmarks)
            identical(one, bookmark) ? one.withId(id) : one,
        ]);
      });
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

  /// Has the store [write], and says whether it did.
  Future<bool> _write(
    String what,
    Future<void> Function(BookmarkStore store) write,
  ) async {
    try {
      final store = _storeOf();
      if (store == null) return false;
      await write(store);
      return true;
    } on Object catch (error) {
      _log(what, error);
      return false;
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
