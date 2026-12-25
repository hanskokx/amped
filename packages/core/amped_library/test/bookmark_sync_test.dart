import "dart:async";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Logins implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};

  @override
  Future<RemoteLogin?> read(String key) async => logins[key];

  @override
  Future<void> write(String key, RemoteLogin login) async =>
      logins[key] = login;

  @override
  Future<void> delete(String key) async => logins.remove(key);
}

/// What a server keeps, whoever is connected to it.
class _Server {
  final Map<String, ServerBookmark> bookmarks = {};
  final Set<String> unplaced = {};
  bool onePerItem = false;
  bool reachable = true;

  /// The items it keeps no bookmarks of, and those it refuses one of.
  final Set<String> without = {};
  final Set<String> refused = {};

  int reads = 0;
  int reading = 0;
  int mostReading = 0;
  int opened = 0;
  int closed = 0;
  final List<String> deleted = [];

  /// Holds up the next read, and the next bookmark that is sent.
  Completer<void>? beforeRead;
  Completer<void>? beforePut;

  void has(String item, int second, {String title = "Theirs"}) =>
      bookmarks["$item@$second"] = ServerBookmark(
        key: "$item@$second",
        itemId: item,
        position: Duration(seconds: second),
        title: title,
      );
}

class _Plain extends RemoteLibrarySource {
  _Plain(this.server) {
    server.opened++;
  }

  final _Server server;
  String sourceId = "";

  @override
  Future<void> check() async {}

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async => add([
    TrackTags(
      SourceLocation.build(sourceId, "a"),
      title: "Song A",
      artist: "Artist",
      duration: const Duration(minutes: 3),
    ),
  ]);

  @override
  String streamUrl(String id) => "http://x/$id";

  @override
  void close() => server.closed++;
}

class _Keeps extends _Plain implements StoresBookmarks {
  _Keeps(super.server);

  @override
  bool get onePerItem => server.onePerItem;

  @override
  bool get keepsTitles => !server.onePerItem;

  @override
  bool get keepsNotes => server.onePerItem;

  @override
  Set<String> get unplacedKeys => server.unplaced;

  @override
  Future<bool> bookmarksItem(String itemId) async =>
      !server.without.contains(itemId);

  @override
  Future<List<ServerBookmark>> bookmarks() async {
    server.reads++;
    server.reading++;
    if (server.reading > server.mostReading) {
      server.mostReading = server.reading;
    }
    try {
      final wait = server.beforeRead;
      server.beforeRead = null;
      final found = server.bookmarks.values.toList();
      await wait?.future;
      if (!server.reachable) throw const FormatException("no answer");
      return wait == null ? server.bookmarks.values.toList() : found;
    } finally {
      server.reading--;
    }
  }

  @override
  Future<String> putBookmark(
    String itemId,
    Duration position, {
    required String title,
    required String note,
  }) async {
    if (title.isEmpty || server.refused.contains(itemId)) {
      throw const FormatException("refused");
    }
    final wait = server.beforePut;
    server.beforePut = null;
    if (server.onePerItem) {
      server.bookmarks.removeWhere((_, b) => b.itemId == itemId);
    }
    server.has(itemId, position.inSeconds, title: title);
    await wait?.future;
    return "$itemId@${position.inSeconds}";
  }

  @override
  Future<void> deleteBookmark(String key) async {
    if (!server.reachable) throw const FormatException("no answer");
    if (server.bookmarks.remove(key) != null) server.deleted.add(key);
  }
}

/// [_Keeps] of a server of audiobooks.
class _KeepsBooks extends _Keeps implements HasBooks {
  _KeepsBooks(super.server);

  @override
  Future<void> loadBooks(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async => add([
    TrackTags(SourceLocation.build(sourceId, "b"), title: "Book"),
  ]);
}

void main() {
  late MemoryTagCache store;
  late BookmarkStore? opened;
  late _Logins logins;
  late _Server server;
  late _Plain Function() connect;
  late LibrarySourceManager sources;
  late Bookmarks bookmarks;
  late BookmarkSync sync;
  late String id;

  setUp(() async {
    store = MemoryTagCache();
    opened = store;
    logins = _Logins();
    server = _Server();
    connect = () => _Keeps(server);
    sources = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: logins,
      remoteFactory: (config, password) => connect()..sourceId = config.id,
    );
    id = (await sources.addNavidrome(
      name: "Server",
      server: "http://one",
      user: "u",
      password: "p",
    )).id;
    bookmarks = Bookmarks(() => opened, sources: sources);
    sync = BookmarkSync(bookmarks, sources);
  });
  tearDown(() {
    sync.dispose();
    bookmarks.dispose();
    sources.dispose();
  });

  String place(String item) => SourceLocation.build(id, item);

  Bookmark mark(String item, int? second, {String title = "Mine"}) => Bookmark(
    location: place(item),
    title: title,
    kind: BookmarkKind.music,
    added: DateTime(2026),
    position: second == null ? null : Duration(seconds: second),
  );

  /// Lets what was started end.
  Future<void> settle() => pumpEventQueue();

  /// Both sides have the bookmarks of [items], at 5 seconds.
  Future<void> share(List<String> items) async {
    await bookmarks.add([for (final item in items) mark(item, 5)]);
    await settle();
    expect(server.bookmarks.keys, [for (final item in items) "$item@5"]);
  }

  int idOf(String item) =>
      bookmarks.all.singleWhere((b) => b.location == place(item)).id;

  test("pushes a new position after it is added", () async {
    await bookmarks.add([mark("a", 5), mark("b", null)]);
    await settle();
    expect(server.bookmarks.keys, ["a@5"]);
    expect(store.marks[idOf("a")]!.remoteKey, "a@5");
    expect(server.opened, server.closed);
  });

  test("bookmarks of whole items and of files start no run", () async {
    final before = server.opened;
    await bookmarks.add([
      mark("b", null),
      mark("x", 5).copyWith(location: "/m/a.mp3"),
    ]);
    await bookmarks.remove([for (final one in bookmarks.all) one.id]);
    await settle();
    expect(server.opened, before);
  });

  test("a source that loads gets what its server has", () async {
    server
      ..has("a", 5)
      ..has("a", 9, title: "");
    await sources.open(id);
    await settle();
    final [first, second] = bookmarks.all;
    expect((first.title, first.artist), ("Theirs", "Artist"));
    expect(first.duration, const Duration(minutes: 3));
    // It has no title there: it takes the track's.
    expect(second.title, "Song A");
    await sync.sync(id);
    expect(bookmarks.all, [first, second]);
  });

  test("a source that is refreshed is synced", () async {
    await sources.open(id);
    await settle();
    server.has("a", 5);
    sources.startRefreshing(
      firstAfter: Duration.zero,
      every: const Duration(hours: 1),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await settle();
    expect(bookmarks.all, hasLength(1));
  });

  test("the bookmarks of a server of books are of books", () async {
    connect = () => _KeepsBooks(server);
    server.has("b", 5);
    await sync.sync(id);
    expect(bookmarks.all.single.kind, BookmarkKind.audiobook);
    // Loading the books syncs too.
    final before = server.reads;
    await sources.openBooks(id);
    await settle();
    expect(server.reads, before + 1);
  });

  test("an edit and a removal on each side reach the other", () async {
    await share(["a", "b", "c"]);
    await bookmarks.edit(idOf("a"), title: "Edited");
    await bookmarks.remove([idOf("b")]);
    await settle();
    expect(server.bookmarks.keys, unorderedEquals(["a@5", "c@5"]));
    expect(server.bookmarks["a@5"]!.title, "Edited");
    expect(store.unsentRemovals, isEmpty);

    server.bookmarks.remove("c@5");
    await sync.sync(id);
    expect(bookmarks.all.single.location, place("a"));
    expect(store.marks, hasLength(1));
  });

  test("an unreachable server changes nothing and keeps the removal", () async {
    await share(["a", "b"]);
    server.reachable = false;
    await bookmarks.remove([idOf("a")]);
    await sync.sync(id);
    expect(server.bookmarks, hasLength(2));
    expect(bookmarks.all.single.location, place("b"));
    expect(store.unsentRemovals, {BookmarkRemoval(id, "a@5")});
    expect(server.opened, server.closed);
  });

  test("an offline removal is sent at the next run", () async {
    await share(["a", "b"]);
    server.reachable = false;
    await bookmarks.remove([idOf("a")]);
    await settle();
    server.reachable = true;
    await sync.sync(id);
    expect(server.deleted, ["a@5"]);
    expect(bookmarks.all.single.location, place("b"));
    expect(store.unsentRemovals, isEmpty);
  });

  test("two calls for one source do not run together", () async {
    final before = server.reads;
    final read = server.beforeRead = Completer();
    final first = sync.sync(id);
    await settle();
    final others = [sync.sync(id), sync.sync(id)];
    await settle();
    expect(server.reads, before + 1);
    read.complete();
    await Future.wait([first, ...others]);
    expect(server.mostReading, 1);
    expect(server.reads, before + 2);
  });

  test("a change during a run causes one more run", () async {
    final before = server.reads;
    final read = server.beforeRead = Completer();
    final run = sync.sync(id);
    await settle();
    await bookmarks.add([mark("a", 5)]);
    await bookmarks.add([mark("b", 5)]);
    read.complete();
    await run;
    expect(server.reads, before + 2);
    expect(server.bookmarks.keys, ["a@5", "b@5"]);
  });

  test("one removed while the server is read is not brought back", () async {
    await share(["a", "b"]);
    final read = server.beforeRead = Completer();
    final run = sync.sync(id);
    await settle();
    await bookmarks.remove([idOf("a")]);
    read.complete();
    await run;
    expect(bookmarks.all.single.location, place("b"));
    expect(server.bookmarks.keys, ["b@5"]);
  });

  test("one removed while it is sent is not brought back", () async {
    await share(["b"]);
    final put = server.beforePut = Completer();
    await bookmarks.add([mark("a", 5)]);
    await settle();
    expect(server.bookmarks, contains("a@5"));
    await bookmarks.remove([idOf("a")]);
    put.complete();
    await settle();
    expect(bookmarks.all.single.location, place("b"));
    expect(server.bookmarks.keys, ["b@5"]);
    expect(store.unsentRemovals, isEmpty);
  });

  test("an edit while it is sent is sent after it", () async {
    final put = server.beforePut = Completer();
    await bookmarks.add([mark("a", 5)]);
    await settle();
    await bookmarks.edit(idOf("a"), title: "Later");
    put.complete();
    await settle();
    expect(server.bookmarks["a@5"]!.title, "Later");
    expect(bookmarks.all.single.title, "Later");
    expect(bookmarks.all.single.dirty, isFalse);
  });

  test("an edited source loses its links and removals only", () async {
    await share(["a", "b"]);
    server.reachable = false;
    await bookmarks.remove([idOf("a")]);
    await settle();
    final old = server;
    server = _Server()..has("c", 5);
    await sources.edit(id, server: "http://two");
    await settle();
    expect(store.unsentRemovals, isEmpty);
    expect(old.bookmarks, hasLength(2));
    // It has neither removed anything nor lost what it had.
    expect(bookmarks.all.map((b) => b.location), contains(place("b")));
    await sync.sync(id);
    expect(server.bookmarks.keys, unorderedEquals(["b@5", "c@5"]));
    expect(server.deleted, isEmpty);
  });

  test("a new name or password of a source keeps its links", () async {
    await share(["a"]);
    await sources.edit(id, name: "Other", password: "new");
    await settle();
    expect(bookmarks.all.single.remoteKey, "a@5");
  });

  test("a new token of Audiobookshelf may be of another user", () async {
    id = (await sources.addAudiobookshelf(
      name: "Books",
      server: "http://books",
      token: "one",
    )).id;
    await share(["a"]);
    server.reachable = false;
    await sources.edit(id, name: "Same");
    await settle();
    expect(bookmarks.all.single.isLinked, isTrue);
    await sources.edit(id, password: "two");
    await settle();
    expect(bookmarks.all.single.remoteKey, isNull);
  });

  test("a source edited during a run is left alone by it", () async {
    await share(["a", "b"]);
    // The old server's answer, which lacks one, comes after the edit.
    server.bookmarks.remove("a@5");
    final read = server.beforeRead = Completer();
    final run = sync.sync(id);
    await settle();
    server = _Server();
    final edit = sources.edit(id, user: "other");
    await settle();
    read.complete();
    await Future.wait([run, edit]);
    expect(bookmarks.all, hasLength(2));
    expect(server.bookmarks, isEmpty);
    await sync.sync(id);
    expect(bookmarks.all, hasLength(2));
    expect(server.bookmarks, hasLength(2));
  });

  test("a source without the capability is ignored", () async {
    connect = () => _Plain(server);
    await bookmarks.add([mark("a", 5)]);
    await sync.sync(id);
    expect(bookmarks.all.single.remoteKey, isNull);
    expect(server.opened, server.closed);
  });

  test("without a login or a source nothing is asked", () async {
    logins.logins.clear();
    final before = server.opened;
    await bookmarks.add([mark("a", 5)]);
    await sync.sync(id);
    await sync.sync("nowhere");
    expect(server.opened, before);
    expect(bookmarks.all.single.remoteKey, isNull);
  });

  test("what the server refuses does not stop the rest", () async {
    server.without.add("a");
    server.refused.add("b");
    await bookmarks.add([mark("a", 5), mark("b", 5), mark("c", 5)]);
    await settle();
    expect(server.bookmarks.keys, ["c@5"]);
    expect(bookmarks.all, hasLength(3));
    server.refused.clear();
    await sync.sync(id);
    expect(server.bookmarks.keys, ["c@5", "b@5"]);
  });

  test("one without a title is sent with its track's", () async {
    await sources.open(id);
    await bookmarks.add([mark("a", 5, title: " "), mark("b", 5, title: "")]);
    await settle();
    expect(server.bookmarks["a@5"]!.title, "Song A");
    expect(server.bookmarks["b@5"]!.title, "b");
  });

  test("the newest of a song replaces the older, which stays here", () async {
    server.onePerItem = true;
    await bookmarks.add([mark("a", 5)]);
    await settle();
    await bookmarks.add([
      mark("a", 9).copyWith(added: DateTime(2026, 2)),
    ]);
    await settle();
    expect(server.bookmarks.keys, ["a@9"]);
    await sync.sync(id);
    expect(bookmarks.all.map((b) => b.position!.inSeconds), [5, 9]);
  });

  test("it waits for the store, so as not to add what is there", () async {
    await store.addBookmark(mark("a", 5).copyWith(remoteKey: () => "a@5"));
    server
      ..has("a", 5)
      ..has("b", 5);
    opened = null;
    final before = server.reads;
    await sync.sync(id);
    expect(bookmarks.all, isEmpty);
    expect(server.reads, before);
    opened = store;
    await bookmarks.load();
    await settle();
    expect(bookmarks.all, hasLength(2));
    expect(server.reads, before + 1);
  });

  test("imported and rebound bookmarks are sent", () async {
    final file = BookmarkFile(
      sources: const {
        "theirs": BookmarkSourceRef(type: "navidrome", server: "http://one"),
        "later": BookmarkSourceRef(type: "navidrome", server: "http://two"),
      },
      folders: const [],
      bookmarks: [
        mark("a", 5).copyWith(
          location: SourceLocation.build("theirs", "a"),
        ),
        mark("b", 5).copyWith(location: SourceLocation.build("later", "b")),
      ],
    );
    await bookmarks.importFile(file, sources.remotes);
    await settle();
    expect(server.bookmarks.keys, ["a@5"]);

    id = (await sources.addNavidrome(
      name: "Two",
      server: "http://two",
      user: "u",
      password: "p",
    )).id;
    await bookmarks.rebind(sources.remotes);
    await settle();
    expect(server.bookmarks.keys, ["a@5", "b@5"]);
    expect(bookmarks.all.every((b) => b.isLinked), isTrue);
  });

  test("a store that can't be read stops the run", () async {
    await share(["a", "b"]);
    server.bookmarks.remove("a@5");
    opened = _NoRemovals(store);
    await sync.sync(id);
    expect(bookmarks.all, hasLength(2));
  });

  test("once disposed it does nothing", () async {
    sync.dispose();
    await bookmarks.add([mark("a", 5)]);
    await sync.sync(id);
    await settle();
    expect(server.reads, 0);
  });
}

/// Can't say what was removed.
class _NoRemovals extends Fake implements BookmarkStore {
  _NoRemovals(this._store);

  final BookmarkStore _store;

  @override
  Future<BookmarkShelf> bookmarks() => _store.bookmarks();

  @override
  Future<List<BookmarkRemoval>> removals() =>
      Future.error(const TagCacheException("busy"));
}
