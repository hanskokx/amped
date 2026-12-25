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

/// The server that the devices share. It keeps bookmarks by user, and of
/// songs ([onePerItem]) one per item.
class _Server {
  _Server({required this.onePerItem});

  final bool onePerItem;
  final Map<String, Map<String, ServerBookmark>> byUser = {};

  /// The users of the tokens; any other token is of "u".
  final Map<String, String> users = {};

  /// The items it no longer has, those it can't be asked about, and those
  /// that take no bookmarks.
  final Set<String> purged = {};
  final Set<String> unknown = {};
  final Set<String> without = {};

  Map<String, ServerBookmark> get bookmarks => of("u");

  Map<String, ServerBookmark> of(String user) =>
      byUser.putIfAbsent(user, () => {});

  /// The seconds and the note of every bookmark of "u", by item.
  Set<(String, int, String)> get kept => {
    for (final one in bookmarks.values)
      (one.itemId, one.position.inSeconds, one.note),
  };

  void put(
    String item,
    int second, {
    String user = "u",
    String title = "Song",
    String note = "",
  }) {
    if (onePerItem) of(user).removeWhere((_, b) => b.itemId == item);
    of(user)["$item@$second"] = ServerBookmark(
      key: "$item@$second",
      itemId: item,
      position: Duration(seconds: second),
      title: title,
      note: note,
    );
  }

  /// The song is gone, and its bookmark with it.
  void purge(String item) {
    purged.add(item);
    bookmarks.removeWhere((_, b) => b.itemId == item);
  }
}

class _Remote extends RemoteLibrarySource implements StoresBookmarks {
  _Remote(this.server, String token) : user = server.users[token] ?? "u";

  final _Server server;
  final String user;

  @override
  Future<void> check() async {}

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async {}

  @override
  String streamUrl(String id) => "http://x/$id";

  @override
  void close() {}

  @override
  bool get onePerItem => server.onePerItem;

  @override
  bool get keepsTitles => !server.onePerItem;

  @override
  bool get keepsNotes => server.onePerItem;

  @override
  Set<String> get unplacedKeys => const {};

  @override
  String get bookmarksOwner => user;

  @override
  Future<bool> hasItem(String itemId) async {
    if (server.unknown.contains(itemId)) {
      throw const FormatException("no answer");
    }
    return !server.purged.contains(itemId);
  }

  @override
  Future<bool> bookmarksItem(String itemId) async =>
      !server.without.contains(itemId);

  @override
  Future<List<ServerBookmark>> bookmarks() async =>
      server.of(user).values.toList();

  @override
  Future<String> putBookmark(
    String itemId,
    Duration position, {
    required String title,
    required String note,
    String? key,
  }) async {
    server.put(
      itemId,
      position.inSeconds,
      user: user,
      title: onePerItem ? "Song" : title,
      note: onePerItem ? note : "",
    );
    return "$itemId@${position.inSeconds}";
  }

  @override
  Future<void> deleteBookmark(String key) async => server.of(user).remove(key);
}

/// A store that can be made to refuse what is written.
class _Store extends MemoryTagCache {
  bool refusesNew = false;
  bool refusesChanges = false;

  @override
  Future<int> addBookmark(Bookmark bookmark) => refusesNew
      ? Future.error(const TagCacheException("full"))
      : super.addBookmark(bookmark);

  @override
  Future<void> updateBookmark(Bookmark bookmark) => refusesChanges
      ? Future.error(const TagCacheException("full"))
      : super.updateBookmark(bookmark);
}

/// A device with its own store, whose source is on the [_Server].
class _Device {
  _Device._(this._server);

  static Future<_Device> on(_Server server, {String token = "p"}) async {
    final device = _Device._(server);
    device.id = server.onePerItem
        ? (await device.sources.addNavidrome(
            name: "Server",
            server: "http://one",
            user: "u",
            password: token,
          )).id
        : (await device.sources.addAudiobookshelf(
            name: "Server",
            server: "http://one",
            token: token,
          )).id;
    device._start(device.store);
    addTearDown(device.dispose);
    return device;
  }

  final _Server _server;
  final store = _Store();
  late final sources = LibrarySourceManager(
    store: MemoryKeyValueStore(),
    local: MediaLibrary(readTags: (files) async => const []),
    credentials: _Logins(),
    remoteFactory: (config, password) => _Remote(_server, password),
  );
  late final String id;
  late Bookmarks bookmarks;
  late BookmarkSync _sync;

  void _start(BookmarkStore? opened) {
    bookmarks = Bookmarks(() => opened, sources: sources);
    _sync = BookmarkSync(bookmarks, sources);
  }

  /// Starts the app again, with the store that [opened] gives.
  Future<void> restart({bool withStore = true}) async {
    await pumpEventQueue();
    _sync.dispose();
    bookmarks.dispose();
    _start(withStore ? store : null);
    await bookmarks.load();
  }

  void dispose() {
    _sync.dispose();
    bookmarks.dispose();
    sources.dispose();
  }

  Future<void> sync() async {
    await _sync.sync(id);
    await pumpEventQueue();
  }

  Future<void> add(
    String item,
    int second, {
    String title = "Mine",
    String note = "",
    int day = 1,
  }) async {
    await bookmarks.add([
      Bookmark(
        location: SourceLocation.build(id, item),
        title: title,
        kind: BookmarkKind.music,
        added: DateTime(2026, 1, day),
        position: Duration(seconds: second),
        note: note,
      ),
    ]);
    await pumpEventQueue();
  }

  Bookmark at(String item, int second) => bookmarks.all.singleWhere(
    (b) =>
        b.location == SourceLocation.build(id, item) &&
        b.position!.inSeconds == second,
  );

  Future<void> edit(String item, int second, {String? title, String? note}) =>
      bookmarks
          .edit(at(item, second).id, title: title, note: note)
          .then((_) => pumpEventQueue());

  Future<void> remove(String item, int second) =>
      bookmarks.remove([at(item, second).id]).then((_) => pumpEventQueue());

  /// The items and seconds of what it has.
  Set<(String, int)> get places => {
    for (final one in bookmarks.all)
      (
        SourceLocation.parse(one.location)!.itemId,
        one.position!.inSeconds,
      ),
  };
}

void main() {
  group("songs:", () {
    late _Server server;
    late _Device desktop;
    late _Device phone;
    setUp(() async {
      server = _Server(onePerItem: true);
      desktop = await _Device.on(server);
      phone = await _Device.on(server);
    });

    test("a new one does not cost the one another device put there", () async {
      await desktop.add("a", 60);
      server.put("a", 300, note: "the solo");
      await desktop.add("a", 540, day: 2);
      expect(server.kept, {("a", 540, "")});
      expect(desktop.places, {("a", 60), ("a", 300), ("a", 540)});
      expect(desktop.at("a", 300).note, "the solo");
      await desktop.sync();
      expect(desktop.places, hasLength(3));
    });

    test("an edit does not cost the one another device put there", () async {
      await desktop.add("a", 60);
      server.put("a", 300, note: "the solo");
      await desktop.edit("a", 60, note: "Edited");
      expect(server.kept, {("a", 60, "Edited")});
      expect(desktop.at("a", 300).note, "the solo");
    });

    test("a replaced one keeps the note it got elsewhere", () async {
      await desktop.add("a", 60);
      server.put("a", 60, note: "the solo");
      await desktop.add("a", 540, day: 2);
      expect(server.kept, {("a", 540, "")});
      expect(desktop.at("a", 60).note, "the solo");
      expect(desktop.at("a", 60).isHeld, isTrue);
    });

    test("one that is replaced on the server stays here", () async {
      await phone.add("a", 300, note: "the solo");
      await desktop.add("a", 540, day: 2);
      await phone.sync();
      expect(phone.places, {("a", 300), ("a", 540)});
      expect(phone.at("a", 300).isHeld, isTrue);
      expect(phone.at("a", 300).note, "the solo");
      expect(phone.at("a", 540).remoteKey, "a@540");
      // Neither device sends its older one over the other's.
      await desktop.sync();
      await phone.sync();
      expect(server.kept, {("a", 540, "")});
      expect(desktop.places, {("a", 300), ("a", 540)});
    });

    test("a removal reaches the other device", () async {
      await desktop.add("a", 60);
      await desktop.add("b", 60);
      await phone.sync();
      await desktop.remove("a", 60);
      await phone.sync();
      expect(phone.places, {("b", 60)});
    });

    test("one of a song that is gone stays here", () async {
      await desktop.add("a", 60);
      await desktop.add("b", 60);
      server.purge("a");
      await desktop.sync();
      expect(desktop.places, {("a", 60), ("b", 60)});
      expect(desktop.at("a", 60).isHeld, isTrue);
    });

    test("one of a song that can't be asked about stays here", () async {
      await desktop.add("a", 60);
      await desktop.add("b", 60);
      server.bookmarks.remove("a@60");
      server.unknown.add("a");
      await desktop.sync();
      expect(desktop.at("a", 60).isHeld, isTrue);
    });

    test("an empty note takes the server's", () async {
      server.put("a", 60, note: "theirs");
      await desktop.add("a", 60);
      expect(desktop.at("a", 60).note, "theirs");
      expect(server.kept, {("a", 60, "theirs")});
    });

    test("of two notes the server's is taken", () async {
      await phone.add("a", 60, note: "phone");
      await desktop.add("a", 60, note: "desktop");
      expect(server.kept, {("a", 60, "phone")});
      expect(desktop.at("a", 60).note, "phone");
    });

    test("an edit survives that its source is another server's", () async {
      await desktop.add("a", 60, note: "old");
      final id = desktop.id;
      // The edit is not sent before the source is edited.
      desktop._sync.dispose();
      await desktop.bookmarks.edit(desktop.at("a", 60).id, note: "edited");
      await desktop.bookmarks.forgetSync(id);
      expect(desktop.at("a", 60).isLinked, isFalse);
      await desktop.restart();
      await desktop.sync();
      expect(server.kept, {("a", 60, "edited")});
    });

    test("an edit of one that stays here wins once it is linked", () async {
      await desktop.add("a", 60, note: "old");
      await desktop.add("a", 540, day: 2);
      await desktop.edit("a", 60, note: "edited");
      server.put("a", 60, note: "theirs");
      await desktop.sync();
      expect(desktop.at("a", 60).note, "edited");
      expect(server.kept, {("a", 60, "edited")});
    });

    test("nothing is replaced that could not be saved here", () async {
      server.put("a", 300, note: "the solo");
      desktop.store.refusesNew = true;
      await desktop.add("a", 540);
      await desktop.sync();
      expect(server.kept, {("a", 300, "the solo")});
      desktop.store.refusesNew = false;
      await desktop.sync();
      expect(server.kept, {("a", 540, "")});
      expect(
        desktop.store.marks.values.map((b) => (b.position!.inSeconds, b.note)),
        contains((300, "the solo")),
      );
    });

    test("nothing is replaced whose note could not be saved here", () async {
      await desktop.add("a", 60);
      server.put("a", 60, note: "the solo");
      desktop.store.refusesChanges = true;
      await desktop.add("a", 540, day: 2);
      await desktop.sync();
      expect(server.kept, {("a", 60, "the solo")});
    });
  });

  group("books:", () {
    late _Server server;
    late _Device desktop;
    late _Device phone;
    setUp(() async {
      server = _Server(onePerItem: false);
      desktop = await _Device.on(server);
      phone = await _Device.on(server);
    });

    test(
      "a server that lost its data costs nothing once it has some",
      () async {
        await desktop.add("a", 60);
        await desktop.add("b", 5);
        server.bookmarks.clear();
        await desktop.sync();
        await phone.add("c", 9);
        await desktop.sync();
        expect(desktop.places, {("a", 60), ("b", 5), ("c", 9)});
        expect(desktop.at("a", 60).isHeld, isTrue);
      },
    );

    test("nor when it was not seen empty", () async {
      await desktop.add("a", 60);
      await desktop.add("b", 5);
      server.bookmarks.clear();
      await phone.add("c", 9);
      await desktop.sync();
      expect(desktop.places, {("a", 60), ("b", 5), ("c", 9)});
      await desktop.sync();
      expect(desktop.places, hasLength(3));
    });

    test("an empty title takes the server's, and an edit wins", () async {
      server
        ..put("a", 60, title: "Theirs")
        ..put("b", 60, title: "Theirs");
      await desktop.add("a", 60, title: "");
      await desktop.add("b", 60);
      expect(desktop.at("a", 60).title, "Theirs");
      expect(desktop.at("b", 60).title, "Theirs");
      expect(server.bookmarks["b@60"]!.title, "Theirs");
      await desktop.edit("b", 60, title: "Edited");
      await phone.sync();
      expect(phone.at("b", 60).title, "Edited");
    });

    test("another token of the same user keeps the links", () async {
      await desktop.add("a", 60);
      await desktop.sources.edit(desktop.id, password: "renewed");
      await pumpEventQueue();
      expect(desktop.at("a", 60).remoteKey, "a@60");
      // So what is removed there meanwhile is still removed here.
      await phone.add("b", 60);
      await phone.remove("a", 60);
      await desktop.sync();
      expect(desktop.places, {("b", 60)});
    });

    test("another user's list removes nothing", () async {
      server
        ..users["other"] = "v"
        ..put("z", 9, user: "v");
      await desktop.add("a", 60);
      await desktop.sources.edit(desktop.id, password: "other");
      await desktop.sync();
      expect(desktop.places, {("a", 60), ("z", 9)});
      expect(server.of("v").keys, unorderedEquals(["a@60", "z@9"]));
      expect(server.bookmarks.keys, ["a@60"]);
    });

    test("a removal is not done to another user", () async {
      server
        ..users["other"] = "v"
        ..put("a", 60, user: "v")
        ..put("z", 9, user: "v");
      await desktop.add("a", 60);
      desktop._sync.dispose();
      await desktop.bookmarks.remove([desktop.at("a", 60).id]);
      await desktop.sources.edit(desktop.id, password: "other");
      await desktop.restart();
      await desktop.sync();
      expect(server.of("v").keys, unorderedEquals(["a@60", "z@9"]));
    });

    test("an edit made while the store is closed removes nothing", () async {
      server
        ..users["other"] = "v"
        ..put("z", 9, user: "v");
      await desktop.add("a", 60);
      await desktop.restart(withStore: false);
      await desktop.sources.edit(desktop.id, password: "other");
      await desktop.restart();
      await desktop.sync();
      expect(desktop.places, {("a", 60), ("z", 9)});
    });

    test("one that the server takes none of does not count as sent", () async {
      server.without.add("pod");
      await desktop.add("a", 60);
      await desktop.add("pod", 5);
      await desktop.sync();
      expect(server.bookmarks.keys, ["a@60"]);
      expect(desktop.at("a", 60).isLinked, isTrue);
      expect(desktop.at("pod", 5).remoteKey, isNull);
    });
  });
}
