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

  /// This plan with nothing to [push] of the items at [locations].
  SyncPlan withoutPushesOf(Set<String> locations) => SyncPlan(
    push: [
      for (final bookmark in push)
        if (!locations.contains(bookmark.location)) bookmark,
    ],
    addLocal: addLocal,
    updateLocal: updateLocal,
    removeLocal: removeLocal,
    unlink: unlink,
    deleteRemote: deleteRemote,
    settled: settled,
  );
}

/// Decides what syncs the bookmarks of positions of the source [sourceId]:
/// [local], of any source, with [remote], all that its server has. Where both
/// sides changed, this device wins.
///
/// With [onePerItem] the server has one bookmark per item at most: the newest
/// here is the one sent, and the others stay on this device.
///
/// [owner] is whose bookmarks [remote] are. One that was synced with another
/// owner is as good as never sent, and a removal for another is left alone.
///
/// Nothing is removed on a doubt; what is linked then stays on this device
/// (held), so that no later answer removes it either:
///
/// * An empty [remote], as a server that lost its data gives it too.
/// * None of several linked ones is there.
/// * One is gone whose item is not in [itemsThere], those of [missingItems]
///   that the server was asked about and still has.
///
/// A key in [unplacedKeys], which the server has but not where, is not gone.
SyncPlan reconcile({
  required String sourceId,
  required String owner,
  required List<Bookmark> local,
  required List<ServerBookmark> remote,
  required List<BookmarkRemoval> removals,
  required Set<String> itemsThere,
  required bool onePerItem,
  required bool keepsTitles,
  required bool keepsNotes,
  required Set<String> unplacedKeys,
  DateTime? now,
}) => _Reconciliation(
  sourceId: sourceId,
  owner: owner,
  local: local,
  remote: remote,
  removals: removals,
  itemsThere: itemsThere,
  keepsTitles: keepsTitles,
  keepsNotes: keepsNotes,
  unplacedKeys: unplacedKeys,
  now: now ?? DateTime.now(),
).plan(onePerItem: onePerItem);

/// The items of which a bookmark that was synced with [owner] is no longer in
/// [remote]: [reconcile] is to be told which of them the server still has.
/// Empty when it would remove nothing anyway.
Set<String> missingItems({
  required String sourceId,
  required String owner,
  required List<Bookmark> local,
  required List<ServerBookmark> remote,
  required Set<String> unplacedKeys,
}) {
  final known = {for (final bookmark in remote) bookmark.key, ...unplacedKeys};
  final linked = _positionsOf(
    sourceId,
    owner,
    local,
  ).where((b) => b.isLinked).toList();
  if (_isDoubtful(linked, remote, known)) return const {};
  return {
    for (final bookmark in linked)
      if (!bookmark.dirty && !known.contains(bookmark.remoteKey))
        SourceLocation.parse(bookmark.location)!.itemId,
  };
}

/// Whether [remote] says so little of the [linked] ones that none of them is
/// taken to be removed; [known] is every key the server has.
bool _isDoubtful(
  List<Bookmark> linked,
  List<ServerBookmark> remote,
  Set<String> known,
) =>
    remote.isEmpty ||
    linked.length > 1 && !linked.any((b) => known.contains(b.remoteKey));

/// Those of [local] that are positions in the source [sourceId], as [owner]
/// knows them: what another one has of them does not count.
List<Bookmark> _positionsOf(
  String sourceId,
  String owner,
  List<Bookmark> local,
) => [
  for (final bookmark in local)
    if (bookmark.position != null &&
        bookmark.origin == null &&
        SourceLocation.parse(bookmark.location)?.sourceId == sourceId)
      bookmark.remoteOwner == owner
          ? bookmark
          : bookmark.copyWith(remoteKey: () => null, remoteOwner: () => null),
];

/// A second of an item.
typedef _Place = (String itemId, int second);

class _Reconciliation {
  _Reconciliation({
    required this.sourceId,
    required this.owner,
    required List<Bookmark> local,
    required this.remote,
    required List<BookmarkRemoval> removals,
    required this.itemsThere,
    required this.keepsTitles,
    required this.keepsNotes,
    required this.unplacedKeys,
    required this.now,
  }) : local = _positionsOf(sourceId, owner, local),
       removed = {
         for (final removal in removals)
           if (removal.sourceId == sourceId && removal.owner == owner)
             removal.key,
       },
       remoteKeys = {for (final bookmark in remote) bookmark.key};

  final String sourceId;
  final String owner;
  final List<Bookmark> local;
  final List<ServerBookmark> remote;
  final Set<String> removed;
  final Set<String> remoteKeys;
  final Set<String> itemsThere;
  final bool keepsTitles;
  final bool keepsNotes;
  final Set<String> unplacedKeys;
  final DateTime now;

  /// Whether nothing is to be removed for want of it on the server.
  late final bool doubtful = _isDoubtful(
    [
      for (final bookmark in local)
        if (bookmark.isLinked) bookmark,
    ],
    remote,
    {...remoteKeys, ...unplacedKeys},
  );

  final List<Bookmark> push = [];
  final List<Bookmark> addLocal = [];
  final List<Bookmark> updateLocal = [];
  final List<int> removeLocal = [];
  final List<int> unlink = [];
  final List<String> deleteRemote = [];
  final List<String> settled = [];

  SyncPlan plan({required bool onePerItem}) {
    final wanted = _withoutRemoved();
    onePerItem ? _matchItems(wanted) : _matchPlaces(wanted);
    return SyncPlan(
      push: push,
      addLocal: addLocal,
      updateLocal: updateLocal,
      removeLocal: removeLocal,
      unlink: unlink,
      deleteRemote: deleteRemote,
      settled: settled,
    );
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
    Bookmark? replaced;
    if (there == null) {
      if (newest != null) _notThere(newest);
    } else if (newest == null) {
      same == null ? addLocal.add(_new(there)) : _link(same, there);
      stands = same;
    } else if (newest.remoteKey == there.key || identical(newest, same)) {
      _link(newest, there);
    } else if (!newest.isLinked || newest.dirty) {
      push.add(newest);
      // The server forgets the one it had.
      if (same == null) {
        addLocal.add(
          _new(there).copyWith(
            added: newest.added.subtract(const Duration(milliseconds: 1)),
            remoteKey: () => Bookmark.heldKey,
          ),
        );
      } else {
        final kept = _withTextOf(there, same);
        if (kept.title != same.title || kept.note != same.note) {
          replaced = same;
          updateLocal.add(
            kept.copyWith(
              remoteKey: () => Bookmark.heldKey,
              remoteOwner: () => owner,
            ),
          );
        }
      }
    } else if (unplacedKeys.contains(newest.remoteKey)) {
      return;
    } else if (same != null) {
      _link(same, there);
      stands = same;
    } else {
      // Another device may have put it there without knowing of the one here.
      addLocal.add(_new(there));
      stands = null;
    }
    for (final bookmark in here) {
      if (!identical(bookmark, stands) &&
          !identical(bookmark, replaced) &&
          !bookmark.isHeld) {
        unlink.add(bookmark.id);
      }
    }
  }

  /// [here] with what [there] has of its title and note. An edit made here is
  /// kept, unless it was never sent and is empty.
  Bookmark _withTextOf(ServerBookmark there, Bookmark here) {
    // What is empty there may be missing for any reason.
    bool takes(String theirs, String ours) =>
        theirs.trim().isNotEmpty &&
        (!here.dirty || !here.isLinked && ours.trim().isEmpty);
    return here.copyWith(
      title: keepsTitles && takes(there.title, here.title) ? there.title : null,
      note: keepsNotes && takes(there.note, here.note) ? there.note : null,
    );
  }

  /// Makes [here] and [there] the same. With [move] it goes to the server's
  /// place, as it is only found there again at exactly that.
  void _link(Bookmark here, ServerBookmark there, {bool move = true}) {
    final merged = _withTextOf(there, here);
    final differs =
        keepsTitles && merged.title != there.title ||
        keepsNotes && merged.note != there.note;
    final sent = differs && (here.dirty || !here.isLinked);
    final linked = merged.copyWith(
      location: move ? SourceLocation.build(sourceId, there.itemId) : null,
      position: move ? there.position : null,
      remoteKey: () => there.key,
      remoteOwner: () => owner,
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
    if (remoteKeys.contains(bookmark.remoteKey) ||
        unplacedKeys.contains(bookmark.remoteKey)) {
      return;
    }
    if (bookmark.dirty && remote.isNotEmpty) {
      push.add(bookmark);
    } else if (doubtful || !itemsThere.contains(_placeOf(bookmark).$1)) {
      unlink.add(bookmark.id);
    } else {
      removeLocal.add(bookmark.id);
    }
  }

  Bookmark _new(ServerBookmark there) => Bookmark(
    location: SourceLocation.build(sourceId, there.itemId),
    title: there.title,
    kind: BookmarkKind.music,
    added: now,
    position: there.position,
    note: there.note,
    remoteKey: there.key,
    remoteOwner: owner,
  );

  static _Place _placeOnServer(ServerBookmark bookmark) =>
      (bookmark.itemId, bookmark.position.inSeconds);

  static _Place _placeOf(Bookmark bookmark) => (
    SourceLocation.parse(bookmark.location)!.itemId,
    bookmark.position!.inSeconds,
  );
}
