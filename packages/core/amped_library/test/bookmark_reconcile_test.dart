import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";

const _source = "s1";
const _owner = "http://one u";

Duration _at(int seconds) => Duration(seconds: seconds);

String _place(String item) => SourceLocation.build(_source, item);

Bookmark _mark(
  int id,
  String item,
  int? second, {
  String? key,
  String title = "Mine",
  String note = "",
  bool dirty = false,
  int day = 1,
  int? folderId,
}) => Bookmark(
  id: id,
  location: _place(item),
  title: title,
  kind: BookmarkKind.music,
  added: DateTime(2026, 1, day),
  position: second == null ? null : _at(second),
  note: note,
  remoteKey: key,
  remoteOwner: key == null ? null : _owner,
  dirty: dirty,
  folderId: folderId,
);

ServerBookmark _there(
  String item,
  int second, {
  String title = "Mine",
  String note = "",
}) => ServerBookmark(
  key: "$item@$second",
  itemId: item,
  position: _at(second),
  title: title,
  note: note,
);

/// Something of another item that both sides have, so that the server's
/// answer is not empty.
final _other = _there("other", 1);
final _otherHere = _mark(99, "other", 1, key: "other@1");

/// A device and a server of which one or many bookmarks per item can be kept.
class _World {
  _World({
    required this.onePerItem,
    required List<Bookmark> local,
    required List<ServerBookmark> remote,
    List<String> removals = const [],
    this.unplaced = const {},
  }) : local = {for (final bookmark in local) bookmark.id: bookmark},
       remote = {for (final bookmark in remote) bookmark.key: bookmark},
       removals = {
         for (final key in removals)
           BookmarkRemoval(_source, key, owner: _owner),
       };

  final bool onePerItem;
  final Map<int, Bookmark> local;
  final Map<String, ServerBookmark> remote;
  final Set<BookmarkRemoval> removals;
  final Set<String> unplaced;
  int _nextId = 1000;

  /// The items the server no longer has.
  final Set<String> purged = {};

  Set<String> missing() => missingItems(
    sourceId: _source,
    owner: _owner,
    local: local.values.toList(),
    remote: remote.values.toList(),
    unplacedKeys: unplaced,
  );

  SyncPlan plan() => reconcile(
    sourceId: _source,
    owner: _owner,
    itemsThere: missing().difference(purged),
    local: local.values.toList(),
    remote: remote.values.toList(),
    removals: removals.toList(),
    onePerItem: onePerItem,
    keepsTitles: !onePerItem,
    keepsNotes: onePerItem,
    unplacedKeys: unplaced,
    now: DateTime(2026, 6),
  );

  SyncPlan run() {
    final plan = this.plan();
    for (final id in plan.unlink) {
      local[id] = local[id]!.copyWith(
        remoteKey: () => Bookmark.heldKey,
        remoteOwner: () => _owner,
      );
    }
    for (final bookmark in plan.updateLocal) {
      local[bookmark.id] = bookmark;
    }
    plan.removeLocal.forEach(local.remove);
    for (final bookmark in plan.addLocal) {
      final id = _nextId++;
      local[id] = bookmark.withId(id);
    }
    for (final key in [...plan.deleteRemote, ...plan.settled]) {
      removals.remove(BookmarkRemoval(_source, key, owner: _owner));
    }
    plan.deleteRemote.forEach(remote.remove);
    for (final bookmark in plan.push) {
      final item = SourceLocation.parse(bookmark.location)!.itemId;
      final sent = ServerBookmark(
        key: "$item@${bookmark.position!.inSeconds}",
        itemId: item,
        position: bookmark.position!,
        title: onePerItem ? "Song" : bookmark.title,
        note: onePerItem ? bookmark.note : "",
      );
      if (onePerItem) remote.removeWhere((_, b) => b.itemId == item);
      remote[sent.key] = sent;
      local[bookmark.id] = bookmark.copyWith(
        remoteKey: () => sent.key,
        remoteOwner: () => _owner,
        dirty: false,
      );
    }
    return plan;
  }
}

void _expectNothing(SyncPlan plan) {
  expect(plan.push, isEmpty, reason: "push");
  expect(plan.addLocal, isEmpty, reason: "addLocal");
  expect(plan.updateLocal, isEmpty, reason: "updateLocal");
  expect(plan.removeLocal, isEmpty, reason: "removeLocal");
  expect(plan.unlink, isEmpty, reason: "unlink");
  expect(plan.deleteRemote, isEmpty, reason: "deleteRemote");
  expect(plan.settled, isEmpty, reason: "settled");
}

void main() {
  _World books(
    List<Bookmark> local,
    List<ServerBookmark> remote, {
    List<String> removals = const [],
    Set<String> unplaced = const {},
  }) => _World(
    onePerItem: false,
    local: local,
    remote: remote,
    removals: removals,
    unplaced: unplaced,
  );
  _World songs(
    List<Bookmark> local,
    List<ServerBookmark> remote, {
    List<String> removals = const [],
    Set<String> unplaced = const {},
  }) => _World(
    onePerItem: true,
    local: local,
    remote: remote,
    removals: removals,
    unplaced: unplaced,
  );

  /// Runs [world], and once more to see that nothing is left to do.
  SyncPlan settle(_World world) {
    final plan = world.run();
    _expectNothing(world.plan());
    return plan;
  }

  for (final (name, make) in [("many per item", books), ("one", songs)]) {
    group("$name:", () {
      test("nothing on either side does nothing", () {
        _expectNothing(make(const [], const []).plan());
      });

      test("what is the same on both sides is left alone", () {
        _expectNothing(make([_otherHere], [_other]).plan());
      });

      test("a removal is sent, and the bookmark is not added again", () {
        final world = make(
          [_otherHere],
          [_other, _there("a", 5)],
          removals: ["a@5", "gone@1"],
        );
        final plan = settle(world);
        expect(plan.deleteRemote, ["a@5"]);
        expect(plan.settled, ["gone@1"]);
        expect(plan.addLocal, isEmpty);
        expect(world.removals, isEmpty);
      });

      test("a bookmark made again after its removal is not removed", () {
        final world = make(
          [_mark(1, "a", 5)],
          [_there("a", 5)],
          removals: ["a@5"],
        );
        final plan = settle(world);
        expect(plan.deleteRemote, isEmpty);
        expect(world.local[1]!.remoteKey, "a@5");
        expect(world.removals, isEmpty);
      });

      test("the same second on both sides is linked", () {
        final world = make([_mark(1, "a", 5)], [_there("a", 5)]);
        final plan = settle(world);
        expect(plan.push, isEmpty);
        expect(world.local[1]!.remoteKey, "a@5");
        expect(world.remote, hasLength(1));
      });

      test("linking takes the server's place in the second", () {
        // Sent at its own place, it would be another one there.
        final world = make(
          [_mark(1, "a", 5, title: "New", note: "New", dirty: true)],
          [
            const ServerBookmark(
              key: "a@5",
              itemId: "a",
              position: Duration(milliseconds: 5400),
            ),
          ],
        );
        final plan = world.plan();
        expect(plan.push.single.position!.inMilliseconds, 5400);
        // Should the push fail, it is still to be sent.
        expect(plan.updateLocal.single.dirty, isTrue);
        expect(plan.updateLocal.single.remoteKey, "a@5");
      });

      test("what is gone on the server is removed here", () {
        final world = make(
          [_otherHere, _mark(1, "a", 5, key: "a@5")],
          [_other],
        );
        expect(settle(world).removeLocal, [1]);
        expect(world.local.keys, [99]);
      });

      test("what was edited here and is gone there is sent again", () {
        final world = make(
          [_otherHere, _mark(1, "a", 5, key: "a@5", dirty: true)],
          [_other],
        );
        final plan = settle(world);
        expect(plan.removeLocal, isEmpty);
        expect(plan.push.single.id, 1);
      });

      test("one of an item that is gone stays on this device", () {
        final world = make(
          [_otherHere, _mark(1, "a", 5, key: "a@5")],
          [_other],
        )..purged.add("a");
        expect(world.missing(), {"a"});
        final plan = settle(world);
        expect(plan.unlink, [1]);
        expect(plan.removeLocal, isEmpty);
      });

      test("when all of several are gone they stay on this device", () {
        final world = make(
          [_mark(1, "a", 5, key: "a@5"), _mark(2, "b", 5, key: "b@5")],
          [_other],
        );
        // There is nothing to ask the server.
        expect(world.missing(), isEmpty);
        final plan = settle(world);
        expect(plan.unlink, [1, 2]);
        expect(plan.removeLocal, isEmpty);
      });

      test("what another user synced is as good as never sent", () {
        final world = make(
          [
            _otherHere,
            _mark(1, "a", 5, key: "a@5").copyWith(remoteOwner: () => "v"),
            _mark(2, "b", 5, key: "b@5").copyWith(remoteOwner: () => null),
          ],
          [_other, _there("c", 1)],
        );
        const removal = BookmarkRemoval(_source, "c@1", owner: "v");
        world.removals.add(removal);
        final plan = settle(world);
        expect(plan.push.map((b) => b.id), [1, 2]);
        expect(plan.removeLocal, isEmpty);
        expect(plan.deleteRemote, isEmpty);
        expect(plan.settled, isEmpty);
        expect(world.removals, {removal});
      });

      test("an empty answer removes nothing and sends nothing again", () {
        final world = make(
          [
            _mark(1, "a", 5, key: "a@5"),
            _mark(2, "b", 5, key: "b@5", dirty: true),
          ],
          const [],
          removals: ["c@1"],
        );
        final plan = settle(world);
        expect(plan.unlink, [1, 2]);
        expect(plan.removeLocal, isEmpty);
        expect(plan.push, isEmpty);
        expect(plan.settled, isEmpty);
        expect(world.local[2]!.dirty, isTrue);
      });

      test("a server that lost all but what is sent now costs nothing", () {
        final world = make(
          [
            _mark(1, "a", 5, key: "a@5"),
            _mark(2, "b", 5, day: 2),
          ],
          const [],
        );
        settle(world);
        expect(world.local.keys, [1, 2]);
        expect(world.remote.keys, ["b@5"]);
        // It has them again: they are linked as before.
        world.remote["a@5"] = _there("a", 5);
        settle(world);
        expect(world.local.keys, [1, 2]);
        expect(world.local[1]!.isLinked, isTrue);
      });

      test("what the server can't place is neither removed nor sent", () {
        final world = make(
          [
            _otherHere,
            _mark(1, "a", 5, key: "a@5"),
            _mark(2, "b", 5, key: "b@5", dirty: true),
          ],
          [_other],
          unplaced: {"a@5", "b@5"},
        );
        _expectNothing(world.plan());
      });

      test("a removal of what the server can't place is sent", () {
        final world = make(
          [_otherHere],
          [_other],
          removals: ["a@5"],
          unplaced: {"a@5"},
        );
        expect(world.plan().deleteRemote, ["a@5"]);
      });

      test("what only the server has is added", () {
        final world = make(
          [_otherHere],
          [_other, _there("a", 5, title: "Theirs", note: "N")],
        );
        final added = settle(world).addLocal.single;
        expect(added.location, _place("a"));
        expect(added.position, _at(5));
        expect(added.title, "Theirs");
        expect(added.note, "N");
        expect(added.remoteKey, "a@5");
        expect(added.added, DateTime(2026, 6));
      });

      test("what was never sent is sent", () {
        final world = make([_mark(1, "a", 5)], const []);
        expect(settle(world).push.single.id, 1);
        expect(world.remote.keys, ["a@5"]);
      });

      test("only this source's positions count", () {
        final world = make(
          [
            _mark(1, "a", null),
            _mark(2, "a", 5).copyWith(location: "/m/a.mp3"),
            _mark(3, "a", 5).copyWith(
              location: SourceLocation.build("s2", "a"),
              remoteKey: () => "a@5",
              remoteOwner: () => _owner,
            ),
            // It waits for its source, which may be another of that id.
            _mark(4, "a", 6).copyWith(origin: () => "x"),
          ],
          [_other],
        );
        world.removals.add(
          const BookmarkRemoval("s2", "other@1", owner: _owner),
        );
        final plan = world.plan();
        expect(plan.push, isEmpty);
        expect(plan.removeLocal, isEmpty);
        expect(plan.deleteRemote, isEmpty);
        expect(plan.settled, isEmpty);
        expect(plan.addLocal, hasLength(1));
      });
    });
  }

  group("many per item:", () {
    test("an edit wins over a change on the server", () {
      final world = books(
        [_mark(1, "a", 5, key: "a@5", title: "Edited", dirty: true)],
        [_there("a", 5, title: "Theirs")],
      );
      settle(world);
      expect(world.local[1]!.title, "Edited");
      expect(world.local[1]!.dirty, isFalse);
      expect(world.remote["a@5"]!.title, "Edited");
    });

    test("a title changed on the server is taken, and the note stays", () {
      final world = books(
        [_mark(1, "a", 5, key: "a@5", note: "Mine")],
        [_there("a", 5, title: "Theirs")],
      );
      expect(settle(world).push, isEmpty);
      expect(world.local[1]!.title, "Theirs");
      expect(world.local[1]!.note, "Mine");
    });

    test("an empty title on the server is not taken", () {
      _expectNothing(
        books(
          [_mark(1, "a", 5, key: "a@5")],
          [_there("a", 5, title: "")],
        ).plan(),
      );
    });

    test("several of an item are all sent", () {
      final world = books([_mark(1, "a", 5), _mark(2, "a", 9)], const []);
      expect(settle(world).push.map((b) => b.id), [1, 2]);
    });

    test("two in one second on the server are one here", () {
      final world = books(const [], [
        _there("a", 5),
        const ServerBookmark(
          key: "a@5.5",
          itemId: "a",
          position: Duration(milliseconds: 5500),
        ),
      ]);
      expect(settle(world).addLocal, hasLength(1));
    });

    test("one that the server now places elsewhere follows it", () {
      final world = books(
        [_mark(1, "file1", 500, key: "k", note: "N")],
        [
          const ServerBookmark(
            key: "k",
            itemId: "file2",
            position: Duration(seconds: 20),
            title: "Mine",
          ),
        ],
      );
      final plan = settle(world);
      expect(plan.addLocal, isEmpty);
      expect(world.local[1]!.location, _place("file2"));
      expect(world.local[1]!.position, _at(20));
      expect(world.local[1]!.note, "N");
    });
  });

  group("one per item:", () {
    test("another place on the server is another one, not a move", () {
      final old = _mark(1, "a", 5, key: "a@5", note: "N", folderId: 7);
      final world = songs([old], [_there("a", 9, title: "Song")]);
      settle(world);
      expect(world.local[1]!.position, _at(5));
      expect(world.local[1]!.isHeld, isTrue);
      expect((world.local[1]!.note, world.local[1]!.folderId), ("N", 7));
      expect(world.local[1000]!.position, _at(9));
      expect(world.local[1000]!.remoteKey, "a@9");
    });

    test("an edit here is sent over another place, which stays here", () {
      final world = songs(
        [_mark(1, "a", 5, key: "a@5", note: "N", dirty: true)],
        [_there("a", 9)],
      );
      final plan = settle(world);
      expect(plan.addLocal.single.position, _at(9));
      expect(plan.addLocal.single.isHeld, isTrue);
      expect(plan.push.single.position, _at(5));
      expect(world.remote.keys, ["a@5"]);
    });

    test("the place of one that stays here links that one", () {
      final world = songs(
        [
          _mark(1, "a", 9, key: Bookmark.heldKey),
          _mark(2, "a", 5, key: "a@5", day: 2),
        ],
        [_there("a", 9)],
      );
      settle(world);
      expect(world.local, hasLength(2));
      expect(world.local[1]!.remoteKey, "a@9");
      expect(world.local[2]!.isHeld, isTrue);
    });

    test("only the newest is sent, and the others stay here", () {
      final world = songs(
        [
          _mark(1, "a", 5),
          _mark(2, "a", 9, day: 3),
          _mark(3, "a", 7, day: 2),
        ],
        const [],
      );
      final plan = settle(world);
      expect(plan.push.single.id, 2);
      expect(plan.unlink, unorderedEquals([1, 3]));
      expect(world.local, hasLength(3));
    });

    test("a newer one replaces the one on the server, which stays here", () {
      final world = songs(
        [
          _mark(1, "a", 5, key: "a@5"),
          _mark(2, "a", 9, day: 2),
        ],
        [_there("a", 5)],
      );
      settle(world);
      expect(world.remote.keys, ["a@9"]);
      expect(world.local, hasLength(2));
      expect(world.local[1]!.isHeld, isTrue);
    });

    test("one of the server that is replaced unseen is kept here", () {
      final world = songs([_mark(1, "a", 9)], [_there("a", 5, note: "T")]);
      settle(world);
      expect(world.remote.keys, ["a@9"]);
      final kept = world.local[1000]!;
      expect((kept.position, kept.note, kept.isHeld), (_at(5), "T", true));
    });

    test("the older ones are not sent once the newest is gone", () {
      final world = songs(
        [
          _otherHere,
          _mark(1, "a", 5, key: Bookmark.heldKey),
          _mark(2, "a", 9, key: "a@9", day: 2),
        ],
        [_other],
      );
      settle(world);
      expect(world.local.keys, [99, 1]);
      expect(world.remote.keys, ["other@1"]);
    });

    test("one that stays here is linked when the server has its place", () {
      final world = songs(
        [_mark(1, "a", 5, key: Bookmark.heldKey)],
        [_there("a", 5)],
      );
      settle(world);
      expect(world.local[1]!.remoteKey, "a@5");
    });

    test("one of another place is added beside those that stay here", () {
      final world = songs(
        [_mark(1, "a", 5, key: Bookmark.heldKey)],
        [_there("a", 9)],
      );
      expect(settle(world).addLocal.single.position, _at(9));
    });

    test("a note changed on the server is taken, and the title stays", () {
      final world = songs(
        [_mark(1, "a", 5, key: "a@5", note: "Old")],
        [_there("a", 5, title: "Song", note: "New")],
      );
      expect(settle(world).push, isEmpty);
      expect(world.local[1]!.note, "New");
      expect(world.local[1]!.title, "Mine");
    });

    test("a note that the server no longer has stays", () {
      _expectNothing(
        songs(
          [_mark(1, "a", 5, key: "a@5", note: "Old")],
          [_there("a", 5)],
        ).plan(),
      );
    });

    test("a new one after a removal is sent, and the old one deleted", () {
      final world = songs(
        [_mark(1, "a", 9)],
        [_there("a", 5)],
        removals: ["a@5"],
      );
      final plan = settle(world);
      expect(plan.deleteRemote, ["a@5"]);
      expect(plan.addLocal, isEmpty);
      expect(world.remote.keys, ["a@9"]);
    });
  });
}
