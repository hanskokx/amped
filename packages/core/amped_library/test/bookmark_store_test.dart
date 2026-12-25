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
}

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
