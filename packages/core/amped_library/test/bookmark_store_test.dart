import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";
import "package:sqlite3/sqlite3.dart";

final _full = Bookmark(
  location: "/m/book.m4b",
  title: "Book",
  kind: BookmarkKind.audiobook,
  added: DateTime(2026, 1, 2, 3, 4, 5, 6),
  artist: "Author",
  duration: const Duration(hours: 2, milliseconds: 7),
  position: const Duration(minutes: 30, milliseconds: 9),
  note: "The good part",
  origin: "subsonic|music.example.com",
  remoteKey: "book@1800",
  remoteOwner: "http://one u",
  dirty: true,
);

final _bare = Bookmark(
  location: "http://radio.example.com/stream",
  title: "Station",
  kind: BookmarkKind.radio,
  added: DateTime(2025),
);

List<Object?> _fields(Bookmark b) => [
  b.id,
  b.location,
  b.title,
  b.kind,
  b.added,
  b.artist,
  b.duration,
  b.position,
  b.note,
  b.folderId,
  b.origin,
  b.remoteKey,
  b.remoteOwner,
  b.dirty,
];

/// What every [BookmarkStore] does.
void _storeTests(Future<TagCache> Function() open) {
  late TagCache cache;
  late BookmarkStore store;
  setUp(() async {
    cache = await open();
    store = cache as BookmarkStore;
  });
  tearDown(() => cache.close());

  test("lists bookmarks oldest first, under the id each was given", () async {
    final later = await store.addBookmark(_full);
    final earlier = await store.addBookmark(_bare);
    expect(later, isNot(earlier));
    final shelf = await store.bookmarks();
    expect(shelf.bookmarks.map((b) => b.id), [earlier, later]);
  });

  test("updates a bookmark by its id", () async {
    final id = await store.addBookmark(_full);
    final other = await store.addBookmark(_bare);
    final folder = await store.addBookmarkFolder("F", BookmarkKind.audiobook);
    final saved = (await store.bookmarks()).bookmarks.last;
    expect(saved.id, id);
    await store.updateBookmark(
      saved.copyWith(
        location: "/m/moved.m4b",
        title: "Renamed",
        note: "",
        position: const Duration(seconds: 1),
        folderId: () => folder,
        origin: () => null,
        remoteKey: () => null,
        remoteOwner: () => null,
        dirty: false,
      ),
    );
    final shelf = await store.bookmarks();
    expect(_fields(shelf.bookmarks.last), [
      id,
      "/m/moved.m4b",
      "Renamed",
      BookmarkKind.audiobook,
      _full.added,
      "Author",
      _full.duration,
      const Duration(seconds: 1),
      "",
      folder,
      null,
      null,
      null,
      false,
    ]);
    expect(shelf.bookmarks.first.id, other);
    expect(shelf.bookmarks.first.title, "Station");
  });

  test("removes the bookmarks asked for", () async {
    final a = await store.addBookmark(_full);
    final b = await store.addBookmark(_bare);
    final c = await store.addBookmark(_bare);
    await store.removeBookmarks(const []);
    await store.removeBookmarks([a, c]);
    expect((await store.bookmarks()).bookmarks.map((e) => e.id), [b]);
  });

  test("keeps folders in the order made, and renames them", () async {
    final a = await store.addBookmarkFolder("A", BookmarkKind.music);
    final b = await store.addBookmarkFolder("B", BookmarkKind.podcast);
    await store.renameBookmarkFolder(a, "Z");
    final folders = (await store.bookmarks()).folders;
    expect(folders.map((f) => [f.id, f.name, f.kind]), [
      [a, "Z", BookmarkKind.music],
      [b, "B", BookmarkKind.podcast],
    ]);
  });

  test("removing a folder keeps its bookmarks outside any folder", () async {
    final gone = await store.addBookmarkFolder("Gone", BookmarkKind.radio);
    final kept = await store.addBookmarkFolder("Kept", BookmarkKind.radio);
    await store.addBookmark(_bare.copyWith(folderId: () => gone));
    await store.addBookmark(_full.copyWith(folderId: () => kept));
    await store.removeBookmarkFolder(gone);
    final shelf = await store.bookmarks();
    expect(shelf.folders.map((f) => f.id), [kept]);
    expect(shelf.bookmarks.map((b) => b.folderId), [null, kept]);
  });

  test("keeps each removal until it is cleared", () async {
    expect(await store.removals(), isEmpty);
    const a = BookmarkRemoval("s1", "song@1");
    const b = BookmarkRemoval("s2", "song@1");
    await store.addRemoval(a);
    await store.addRemoval(b);
    await store.addRemoval(a);
    expect(await store.removals(), [a, b]);
    await store.clearRemoval(a);
    expect(await store.removals(), [b]);
    // The same key of another user is another bookmark.
    const theirs = BookmarkRemoval("s2", "song@1", owner: "v");
    await store.addRemoval(theirs);
    await store.clearRemoval(b);
    expect(await store.removals(), [theirs]);
  });
}

/// The bookmarks' tables of the version that did not sync, with a bookmark.
void _writeOldDatabase(String path) => sqlite3.open(path)
  ..execute("""
      CREATE TABLE bookmarks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        location TEXT NOT NULL,
        title TEXT NOT NULL,
        kind TEXT NOT NULL,
        added_at INTEGER NOT NULL,
        artist TEXT,
        duration_ms INTEGER,
        position_ms INTEGER,
        note TEXT NOT NULL,
        folder_id INTEGER,
        origin TEXT
      )""")
  ..execute("""
      CREATE TABLE bookmark_folders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        kind TEXT NOT NULL
      )""")
  ..execute(_oldInsert, ["Old"])
  ..close();

/// How that version adds a bookmark.
const _oldInsert =
    "INSERT INTO bookmarks (location, title, kind, added_at, artist, "
    "duration_ms, position_ms, note, folder_id, origin) "
    "VALUES ('/m/a.mp3', ?, 'music', 0, 'A', 9, 5, 'N', NULL, NULL)";

void main() {
  group("SqliteTagCache", () {
    late Directory dir;
    late String path;
    setUp(() {
      dir = Directory.systemTemp.createTempSync("amped_bookmarks");
      path = "${dir.path}/library.db";
    });
    tearDown(() => dir.deleteSync(recursive: true));

    _storeTests(() => SqliteTagCache.open(path));

    test("every field survives closing and opening", () async {
      var cache = await SqliteTagCache.open(path);
      final folder = await cache.addBookmarkFolder("F", BookmarkKind.audiobook);
      final full = _full.copyWith(folderId: () => folder);
      final fullId = await cache.addBookmark(full);
      final bareId = await cache.addBookmark(_bare);
      await cache.close();

      cache = await SqliteTagCache.open(path);
      addTearDown(cache.close);
      final shelf = await cache.bookmarks();
      expect(_fields(shelf.bookmarks.first), [
        bareId,
        ..._fields(_bare).skip(1),
      ]);
      expect(_fields(shelf.bookmarks.last), [
        fullId,
        ..._fields(full).skip(1),
      ]);
      expect(shelf.folders.single.name, "F");
    });

    test(
      "a database without bookmarks reads as empty and has no bookmarks table",
      () async {
        final cache = await SqliteTagCache.open(path);
        final shelf = await cache.bookmarks();
        expect(shelf.bookmarks, isEmpty);
        expect(shelf.folders, isEmpty);
        expect(await cache.removals(), isEmpty);
        await cache.close();
        final db = sqlite3.open(path);
        addTearDown(db.close);
        expect(
          db.select(
            "SELECT name FROM sqlite_master WHERE name LIKE 'bookmark%'",
          ),
          isEmpty,
        );
      },
    );

    test("an old database gains the columns and keeps its bookmarks", () async {
      _writeOldDatabase(path);
      // Reading comes first, before anything is written.
      var cache = await SqliteTagCache.open(path);
      final old = (await cache.bookmarks()).bookmarks.single;
      expect(old.title, "Old");
      expect(old.note, "N");
      expect(old.remoteKey, isNull);
      expect(old.dirty, isFalse);
      expect(await cache.removals(), isEmpty);
      await cache.updateBookmark(
        old.copyWith(remoteKey: () => "a@5", dirty: true),
      );
      await cache.close();

      // The old version still adds to it.
      sqlite3.open(path)
        ..execute(_oldInsert, ["Newer"])
        ..close();
      cache = await SqliteTagCache.open(path);
      addTearDown(cache.close);
      final both = (await cache.bookmarks()).bookmarks;
      expect(both.map((b) => (b.title, b.remoteKey, b.dirty)), [
        ("Old", "a@5", true),
        ("Newer", null, false),
      ]);
    });

    test("removals that don't say whose they are are dropped", () async {
      sqlite3.open(path)
        ..execute("""
            CREATE TABLE bookmark_removals (
              source_id TEXT NOT NULL,
              remote_key TEXT NOT NULL,
              PRIMARY KEY (source_id, remote_key)
            )""")
        ..execute("INSERT INTO bookmark_removals VALUES ('s1', 'a@5')")
        ..close();
      final cache = await SqliteTagCache.open(path);
      addTearDown(cache.close);
      expect(await cache.removals(), isEmpty);
      const removal = BookmarkRemoval("s1", "a@5", owner: "u");
      await cache.addRemoval(removal);
      expect(await cache.removals(), [removal]);
    });

    test("an old database can be written to before it is read", () async {
      _writeOldDatabase(path);
      final cache = await SqliteTagCache.open(path);
      addTearDown(cache.close);
      await cache.addBookmark(_full);
      expect(
        (await cache.bookmarks()).bookmarks.map((b) => b.remoteKey),
        [null, "book@1800"],
      );
    });

    test("rows of a kind it does not know are left out", () async {
      var cache = await SqliteTagCache.open(path);
      await cache.addBookmarkFolder("F", BookmarkKind.music);
      await cache.addBookmark(_bare);
      await cache.close();
      sqlite3.open(path)
        ..execute(
          "INSERT INTO bookmarks (location, title, kind, added_at, note) "
          "VALUES ('x', 'X', 'hologram', 0, '')",
        )
        ..execute(
          "INSERT INTO bookmark_folders (name, kind) VALUES ('H', 'hologram')",
        )
        ..close();

      cache = await SqliteTagCache.open(path);
      addTearDown(cache.close);
      final shelf = await cache.bookmarks();
      expect(shelf.bookmarks.single.title, "Station");
      expect(shelf.folders.single.name, "F");
    });

    test("a change of the tag schema keeps bookmarks", () async {
      var cache = await SqliteTagCache.open(path);
      await cache.addBookmarkFolder("F", BookmarkKind.music);
      await cache.addBookmark(_bare);
      await cache.close();
      sqlite3.open(path)
        ..userVersion = 1
        ..close();

      cache = await SqliteTagCache.open(path);
      addTearDown(cache.close);
      final shelf = await cache.bookmarks();
      expect(shelf.bookmarks.single.title, "Station");
      expect(shelf.folders.single.name, "F");
    });
  });

  group("MemoryTagCache", () => _storeTests(() async => MemoryTagCache()));
}
