import "dart:async";

import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";

import "../classes/bookmark.dart";
import "../classes/bookmark_reconcile.dart";
import "bookmarks.dart";
import "library_source_manager.dart";

/// Keeps the bookmarks of positions the same here and on the servers that
/// keep them ([StoresBookmarks]). It runs for a source when that loads or is
/// refreshed, and when one of its bookmarks is changed here.
///
/// What could not be sent is sent by a later run. Nobody is asked for a login,
/// and nothing is removed when the server can't be read.
class BookmarkSync {
  BookmarkSync(this._bookmarks, this._sources) {
    _bookmarks
      ..onPositionsChanged = _syncAll
      ..addListener(_syncWaiting);
    _sources
      ..onSourceLoaded = _syncSoon
      ..onSourceChanged = _forget;
  }

  final Bookmarks _bookmarks;
  final LibrarySourceManager _sources;

  /// The runs going on, by source.
  final Map<String, Future<void>> _running = {};

  /// The sources that were to be synced while they were.
  final Set<String> _again = {};

  /// The sources that were to be synced before the bookmarks were read.
  final Set<String> _waiting = {};

  /// How often each source became another server's or user's: a run that began
  /// before that has nothing to say of it.
  final Map<String, int> _changes = {};
  bool _disposed = false;

  /// Syncs the bookmarks of the source [sourceId]. While that is being done
  /// already, it is done once more after it. Never throws.
  Future<void> sync(String sourceId) {
    if (_disposed) return Future.value();
    if (_running[sourceId] case final running?) {
      _again.add(sourceId);
      return running;
    }
    return _running[sourceId] = _runAll(sourceId);
  }

  Future<void> _runAll(String sourceId) async {
    // Not before it is known to be running.
    await null;
    do {
      _again.remove(sourceId);
      try {
        await _run(sourceId);
      } on Object catch (error) {
        _log("sync the bookmarks", sourceId, error);
      }
    } while (!_disposed && _again.contains(sourceId));
    _again.remove(sourceId);
    unawaited(_running.remove(sourceId));
  }

  Future<void> _run(String sourceId) async {
    final change = _changes[sourceId];
    bool isStale() => _disposed || _changes[sourceId] != change;
    if (!await _bookmarks.readStore()) {
      _waiting.add(sourceId);
      return;
    }
    await _sources.withRemote(sourceId, (remote) async {
      if (remote case final StoresBookmarks server) {
        await _syncWith(server, sourceId, isStale, books: remote is HasBooks);
      }
    });
  }

  Future<void> _syncWith(
    StoresBookmarks server,
    String sourceId,
    bool Function() isStale, {
    required bool books,
  }) async {
    final remote = await server.bookmarks();
    final owner = server.bookmarksOwner;
    final itemsThere = await _itemsThere(server, sourceId, remote, isStale);
    final plan = await _bookmarks.applySync(
      (local, removals) => reconcile(
        sourceId: sourceId,
        owner: owner,
        itemsThere: itemsThere,
        local: local,
        remote: remote,
        removals: removals,
        onePerItem: server.onePerItem,
        keepsTitles: server.keepsTitles,
        keepsNotes: server.keepsNotes,
        unplacedKeys: server.unplacedKeys,
      ),
      sourceId: sourceId,
      owner: owner,
      complete: (bookmark) => _completed(bookmark, books: books),
      isStale: isStale,
    );
    if (plan == null) return;
    for (final key in plan.deleteRemote) {
      if (isStale()) return;
      try {
        await server.deleteBookmark(key);
        await _bookmarks.removalSent(
          BookmarkRemoval(sourceId, key, owner: owner),
        );
      } on Object catch (error) {
        _log("remove a bookmark on the server", sourceId, error);
      }
    }
    for (final bookmark in plan.push) {
      if (isStale()) return;
      // Removed since: what the server has of it goes in the next run.
      if (_bookmarks.byId(bookmark.id) == null) continue;
      try {
        final itemId = SourceLocation.parse(bookmark.location)!.itemId;
        if (!await server.bookmarksItem(itemId)) continue;
        if (isStale()) return;
        final key = await server.putBookmark(
          itemId,
          bookmark.position!,
          title: _titleOf(bookmark, itemId),
          note: bookmark.note,
          key: bookmark.isLinked ? bookmark.remoteKey : null,
        );
        final kept = await _bookmarks.pushed(
          bookmark,
          BookmarkRemoval(sourceId, key, owner: owner),
          isStale: isStale,
        );
        if (!kept) _again.add(sourceId);
      } on Object catch (error) {
        _log("send a bookmark to the server", sourceId, error);
      }
    }
  }

  /// Those items that a bookmark is gone of on the [server], which it still
  /// has. One it can't say that of is left out.
  Future<Set<String>> _itemsThere(
    StoresBookmarks server,
    String sourceId,
    List<ServerBookmark> remote,
    bool Function() isStale,
  ) async {
    final there = <String>{};
    final missing = missingItems(
      sourceId: sourceId,
      owner: server.bookmarksOwner,
      local: _bookmarks.all,
      remote: remote,
      unplacedKeys: server.unplacedKeys,
    );
    for (final itemId in missing) {
      if (isStale()) break;
      try {
        if (await server.hasItem(itemId)) there.add(itemId);
      } on Object catch (error) {
        _log("look for a bookmarked item on the server", sourceId, error);
      }
    }
    return there;
  }

  /// [bookmark], of which only the server told, with what its source has read
  /// of the item. A server of [books] has bookmarks in nothing else.
  Bookmark _completed(Bookmark bookmark, {required bool books}) {
    final Bookmark(:location) = bookmark;
    final item = _sources.itemOf(location);
    return Bookmark(
      location: location,
      title: _titleOf(bookmark, SourceLocation.parse(location)!.itemId),
      kind: books ? BookmarkKind.audiobook : bookmarkKindOf(_sources, location),
      added: bookmark.added,
      artist: item?.artist,
      duration: item?.duration,
      position: bookmark.position,
      note: bookmark.note,
      remoteKey: bookmark.remoteKey,
      remoteOwner: bookmark.remoteOwner,
    );
  }

  /// The title of [bookmark], else of its item; a server may refuse none.
  String _titleOf(Bookmark bookmark, String itemId) =>
      bookmark.title.trim().isNotEmpty
      ? bookmark.title
      : _sources.itemOf(bookmark.location)?.title ?? itemId;

  void _syncSoon(String sourceId) => unawaited(sync(sourceId));

  void _syncAll(Set<String> sourceIds) => sourceIds.forEach(_syncSoon);

  void _syncWaiting() {
    if (_waiting.isEmpty || !_bookmarks.isStored) return;
    final waiting = _waiting.toSet();
    _waiting.clear();
    _syncAll(waiting);
  }

  /// The source is another server's or user's now: what was synced says
  /// nothing of that one. Should forgetting it fail, `reconcile` still goes by
  /// whose it is.
  Future<void> _forget(String sourceId) {
    _changes.update(sourceId, (count) => count + 1, ifAbsent: () => 1);
    return _bookmarks.forgetSync(sourceId);
  }

  void _log(String what, String sourceId, Object error) => Arcane.log(
    "Could not $what",
    metadata: {
      "source": _sources.nameOf(sourceId) ?? sourceId,
      "error": Redaction.redactError(error),
    },
    level: Level.warning,
    module: "BookmarkSync",
  );

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _bookmarks
      ..onPositionsChanged = null
      ..removeListener(_syncWaiting);
    _sources
      ..onSourceLoaded = null
      ..onSourceChanged = null;
  }
}
