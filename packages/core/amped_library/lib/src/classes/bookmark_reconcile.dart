import "package:amped_media_source/amped_media_source.dart";
import "package:flutter/foundation.dart";

import "bookmark.dart";

/// What makes the bookmarks of a source the same here and on its server. What
/// is done here goes first, then [deleteRemote], then [push].
@immutable
class SyncPlan {
  const SyncPlan({
    required this.push,
    required this.addLocal,
    required this.updateLocal,
    required this.removeLocal,
    required this.unlink,
    required this.deleteRemote,
    required this.settled,
  });

  /// To put on the server, at the position they have here.
  final List<Bookmark> push;

  /// To keep here. Their kind, artist and duration are not known to the
  /// server.
  final List<Bookmark> addLocal;

  /// To replace the bookmarks here that have their ids.
  final List<Bookmark> updateLocal;

  /// The ids of those to remove here.
  final List<int> removeLocal;

  /// The ids of those that stay on this device from now on
  /// ([Bookmark.heldKey]).
  final List<int> unlink;

  /// The keys of those to remove on the server.
  final List<String> deleteRemote;

  /// The keys of the removals that have nothing left to remove.
  final List<String> settled;
}

/// Decides what syncs the bookmarks of positions of the source [sourceId]:
/// [local], of any source, with [remote], all that its server has. Where both
/// sides changed, this device wins.
///
/// With [onePerItem] the server has one bookmark per item at most: the newest
/// here is the one sent, and the others stay on this device.
///
/// Nothing is removed on a doubt. An empty [remote] is one, as a server that
/// lost its data gives it too: it removes and sends again nothing that is
/// linked. So is a key in [unplacedKeys], which the server has but not where.
SyncPlan reconcile({
  required String sourceId,
  required List<Bookmark> local,
  required List<ServerBookmark> remote,
  required List<BookmarkRemoval> removals,
  required bool onePerItem,
  required bool keepsTitles,
  required bool keepsNotes,
  required Set<String> unplacedKeys,
  DateTime? now,
}) => _Reconciliation(
  sourceId: sourceId,
  local: local,
  remote: remote,
  removals: removals,
  keepsTitles: keepsTitles,
  keepsNotes: keepsNotes,
  unplacedKeys: unplacedKeys,
  now: now ?? DateTime.now(),
).._run(onePerItem: onePerItem);

/// A second of an item.
typedef _Place = (String itemId, int second);

class _Reconciliation implements SyncPlan {
  _Reconciliation({
    required this.sourceId,
    required List<Bookmark> local,
    required this.remote,
    required List<BookmarkRemoval> removals,
    required this.keepsTitles,
    required this.keepsNotes,
    required this.unplacedKeys,
    required this.now,
  }) : local = [
         for (final bookmark in local)
           if (bookmark.position != null &&
               bookmark.origin == null &&
               SourceLocation.parse(bookmark.location)?.sourceId == sourceId)
             bookmark,
       ],
       removed = {
         for (final removal in removals)
           if (removal.sourceId == sourceId) removal.key,
       },
       remoteKeys = {for (final bookmark in remote) bookmark.key};

  final String sourceId;
  final List<Bookmark> local;
  final List<ServerBookmark> remote;
  final Set<String> removed;
  final Set<String> remoteKeys;
  final bool keepsTitles;
  final bool keepsNotes;
  final Set<String> unplacedKeys;
  final DateTime now;

  @override
  final List<Bookmark> push = [];
  @override
  final List<Bookmark> addLocal = [];
  @override
  final List<Bookmark> updateLocal = [];
  @override
  final List<int> removeLocal = [];
  @override
  final List<int> unlink = [];
  @override
  final List<String> deleteRemote = [];
  @override
  final List<String> settled = [];

  void _run({required bool onePerItem}) {
    final wanted = _withoutRemoved();
    onePerItem ? _matchItems(wanted) : _matchPlaces(wanted);
    if (remote.isEmpty && push.isNotEmpty) {
      // The next answer has what is sent now, and would then say that the
      // rest is gone.
      final sent = {for (final bookmark in push) bookmark.id};
      for (final bookmark in local) {
        if (bookmark.isLinked &&
            !unplacedKeys.contains(bookmark.remoteKey) &&
            !sent.contains(bookmark.id)) {
          _hold(bookmark);
        }
      }
    }
  }

  /// Sorts out the removals, and gives what is on the server but for what they
  /// remove there. One that was made again here since is not to be removed.
  List<ServerBookmark> _withoutRemoved() {
    final here = {for (final bookmark in local) _placeOf(bookmark)};
    final linked = {for (final bookmark in local) bookmark.remoteKey};
    final again = {
      for (final bookmark in remote)
        if (here.contains(_placeOnServer(bookmark)) ||
            linked.contains(bookmark.key))
          bookmark.key,
    };
    for (final key in removed) {
      if (again.contains(key)) {
        settled.add(key);
      } else if (remoteKeys.contains(key) || unplacedKeys.contains(key)) {
        deleteRemote.add(key);
      } else if (remote.isNotEmpty) {
        settled.add(key);
      }
    }
    return [
      for (final bookmark in remote)
        if (!deleteRemote.contains(bookmark.key)) bookmark,
    ];
  }

  /// Any number per item: they are the same by their key, else by their place.
  void _matchPlaces(List<ServerBookmark> wanted) {
    final byKey = {for (final bookmark in wanted) bookmark.key: bookmark};
    final alone = <Bookmark>[];
    final taken = <_Place>{for (final bookmark in local) _placeOf(bookmark)};
    for (final bookmark in local) {
      final there = byKey.remove(bookmark.remoteKey);
      if (there == null) {
        alone.add(bookmark);
        continue;
      }
      final place = _placeOnServer(there);
      final moves = place != _placeOf(bookmark);
      // Never two of one place.
      _link(bookmark, there, move: !moves || taken.add(place));
    }
    for (final bookmark in alone) {
      final there = byKey.values
          .where((b) => _placeOnServer(b) == _placeOf(bookmark))
          .firstOrNull;
      if (there != null) {
        byKey.remove(there.key);
        _link(bookmark, there);
      } else {
        _notThere(bookmark);
      }
    }
    for (final there in byKey.values) {
      if (taken.add(_placeOnServer(there))) addLocal.add(_new(there));
    }
  }

  /// One per item: the newest here stands for the item on the server.
  void _matchItems(List<ServerBookmark> wanted) {
    final there = <String, ServerBookmark>{};
    for (final bookmark in wanted) {
      there.putIfAbsent(bookmark.itemId, () => bookmark);
    }
    final here = <String, List<Bookmark>>{};
    for (final bookmark in local) {
      here.putIfAbsent(_placeOf(bookmark).$1, () => []).add(bookmark);
    }
    for (final itemId in {...here.keys, ...there.keys}) {
      _matchItem(here[itemId] ?? const [], there[itemId]);
    }
  }

  void _matchItem(List<Bookmark> here, ServerBookmark? there) {
    Bookmark? newest;
    for (final bookmark in here) {
      if (bookmark.isHeld) continue;
      if (newest == null || !bookmark.added.isBefore(newest.added)) {
        newest = bookmark;
      }
    }
    final same = there == null
        ? null
        : here.where((b) => _placeOf(b) == _placeOnServer(there)).firstOrNull;
    var stands = newest;
    if (there == null) {
      if (newest != null) _notThere(newest);
    } else if (newest == null) {
      same == null ? addLocal.add(_new(there)) : _link(same, there);
      stands = same;
    } else if (newest.remoteKey == there.key || identical(newest, same)) {
      _link(newest, there);
    } else if (!newest.isLinked || newest.dirty) {
      push.add(newest);
      // The server forgets the one it had. Nobody here has seen it, unless it
      // is one of here that moved.
      if (same == null && !here.any((b) => b.isLinked)) {
        addLocal.add(
          _new(there).copyWith(
            added: newest.added.subtract(const Duration(milliseconds: 1)),
            remoteKey: () => Bookmark.heldKey,
          ),
        );
      }
    } else if (unplacedKeys.contains(newest.remoteKey)) {
      return;
    } else if (same != null) {
      _link(same, there);
      stands = same;
    } else {
      updateLocal.add(
        newest.copyWith(
          position: there.position,
          remoteKey: () => there.key,
        ),
      );
    }
    for (final bookmark in here) {
      if (!identical(bookmark, stands) && !bookmark.isHeld) _hold(bookmark);
    }
  }

  /// Makes [here] and [there] the same. With [move] it goes to the server's
  /// place, as it is only found there again at exactly that.
  void _link(Bookmark here, ServerBookmark there, {bool move = true}) {
    final ours = here.dirty || !here.isLinked;
    final differs =
        keepsTitles && here.title != there.title ||
        keepsNotes && here.note != there.note;
    final sent = ours && differs;
    // What is empty there may be missing for any reason.
    final theirTitle = !ours && keepsTitles && there.title.trim().isNotEmpty;
    final theirNote = !ours && keepsNotes && there.note.isNotEmpty;
    final linked = here.copyWith(
      location: move ? SourceLocation.build(sourceId, there.itemId) : null,
      position: move ? there.position : null,
      title: theirTitle ? there.title : null,
      note: theirNote ? there.note : null,
      remoteKey: () => there.key,
      // Until the server has it.
      dirty: sent,
    );
    if (linked.location != here.location ||
        linked.position != here.position ||
        linked.title != here.title ||
        linked.note != here.note ||
        linked.remoteKey != here.remoteKey ||
        linked.dirty != here.dirty) {
      updateLocal.add(linked);
    }
    if (sent) push.add(linked);
  }

  /// What becomes of [bookmark], which the server doesn't have.
  void _notThere(Bookmark bookmark) {
    if (bookmark.isHeld) return;
    if (!bookmark.isLinked) {
      push.add(bookmark);
      return;
    }
    if (remote.isEmpty ||
        remoteKeys.contains(bookmark.remoteKey) ||
        unplacedKeys.contains(bookmark.remoteKey)) {
      return;
    }
    bookmark.dirty ? push.add(bookmark) : removeLocal.add(bookmark.id);
  }

  void _hold(Bookmark bookmark) {
    if (!unlink.contains(bookmark.id)) unlink.add(bookmark.id);
  }

  Bookmark _new(ServerBookmark there) => Bookmark(
    location: SourceLocation.build(sourceId, there.itemId),
    title: there.title,
    kind: BookmarkKind.music,
    added: now,
    position: there.position,
    note: there.note,
    remoteKey: there.key,
  );

  static _Place _placeOnServer(ServerBookmark bookmark) =>
      (bookmark.itemId, bookmark.position.inSeconds);

  static _Place _placeOf(Bookmark bookmark) => (
    SourceLocation.parse(bookmark.location)!.itemId,
    bookmark.position!.inSeconds,
  );
}
