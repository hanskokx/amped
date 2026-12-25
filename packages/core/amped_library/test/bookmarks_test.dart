import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

Bookmark _mark(
  String location, {
  BookmarkKind kind = BookmarkKind.music,
  Duration? position,
  String title = "T",
  DateTime? added,
  int? folderId,
}) => Bookmark(
  location: location,
  title: title,
  kind: kind,
  added: added ?? DateTime(2026),
  position: position,
  folderId: folderId,
);

/// Fails every call.
class _BrokenStore extends Fake implements BookmarkStore {
  int calls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls++;
    return Future<Never>.error(const TagCacheException("disk full"));
  }
}

/// Fails the first read.
class _FlakyCache extends MemoryTagCache {
  bool _failed = false;

  @override
  Future<BookmarkShelf> bookmarks() {
    if (_failed) return super.bookmarks();
    _failed = true;
    return Future.error(const TagCacheException("busy"));
  }
}

class _Sources extends Fake implements LibrarySourceManager {
  _Sources({
    this.books = const {},
    this.podcasts = const {},
    this.videos = const {},
  });

  final Set<String> books;
  final Set<String> podcasts;
  final Set<String> videos;

  @override
  bool isBook(String location) => books.contains(location);

  @override
  bool isPodcast(String location) => podcasts.contains(location);

  @override
  bool isVideo(String location) => videos.contains(location);
}

void main() {
  late MemoryTagCache store;
  late Bookmarks bookmarks;
  late int notified;
  setUp(() async {
    store = MemoryTagCache();
    bookmarks = Bookmarks(() => store);
    addTearDown(bookmarks.dispose);
    await bookmarks.load();
    notified = 0;
    bookmarks.addListener(() => notified++);
  });

  Future<Bookmarks> reopened() async {
    final again = Bookmarks(() => store);
    addTearDown(again.dispose);
    await again.load();
    return again;
  }

  test("an added bookmark is listed and kept", () async {
    await bookmarks.add([_mark("a", title: "A")]);
    expect(notified, 1);
    final added = bookmarks.all.single;
    expect(added.title, "A");
    expect(bookmarks.byId(added.id), same(added));
    expect(bookmarks.has(BookmarkKind.music), isTrue);
    expect(bookmarks.has(BookmarkKind.radio), isFalse);
    expect((await reopened()).all.single.id, added.id);
  });

  test("lists oldest first, by kind", () async {
    await bookmarks.add([
      _mark("new", added: DateTime(2026, 3)),
      _mark("old", added: DateTime(2026, 1)),
      _mark("radio", kind: BookmarkKind.radio, added: DateTime(2026, 2)),
    ]);
    expect(bookmarks.all.map((b) => b.location), ["old", "radio", "new"]);
    expect(bookmarks.of(BookmarkKind.music).map((b) => b.location), [
      "old",
      "new",
    ]);
  });

  test("an item is bookmarked once per location", () async {
    await bookmarks.add([_mark("a", title: "first"), _mark("a")]);
    await bookmarks.add([_mark("a"), _mark("b")]);
    expect(bookmarks.all.map((b) => (b.location, b.title)), [
      ("a", "first"),
      ("b", "T"),
    ]);
    expect(store.marks, hasLength(2));
  });

  test("adding nothing new notifies nobody", () async {
    await bookmarks.add([_mark("a")]);
    notified = 0;
    await bookmarks.add([_mark("a")]);
    expect(notified, 0);
  });

  test("adds made at once are still told apart", () async {
    await Future.wait([
      bookmarks.add([_mark("a")]),
      bookmarks.add([_mark("a")]),
    ]);
    expect(bookmarks.all, hasLength(1));
    expect(store.marks, hasLength(1));
  });

  test("positions in the same second are one bookmark", () async {
    await bookmarks.add([
      _mark("a", position: const Duration(milliseconds: 5100)),
      _mark("a", position: const Duration(milliseconds: 5900)),
    ]);
    expect(
      bookmarks.all.single.position,
      const Duration(milliseconds: 5100),
    );
  });

  test("positions a second apart are two", () async {
    await bookmarks.add([
      _mark("a", position: const Duration(seconds: 5)),
      _mark("a", position: const Duration(seconds: 6)),
    ]);
    expect(bookmarks.all, hasLength(2));
  });

  test("an item and a position bookmark of one location both stay", () async {
    await bookmarks.add([
      _mark("a"),
      _mark("a", position: Duration.zero),
    ]);
    expect(bookmarks.all.map((b) => b.position), [null, Duration.zero]);
  });

  test("edits the title and the note", () async {
    await bookmarks.add([_mark("a", title: "A")]);
    final id = bookmarks.all.single.id;
    await bookmarks.edit(id, note: "n");
    expect(bookmarks.byId(id)!.title, "A");
    await bookmarks.edit(id, title: "B");
    expect(bookmarks.byId(id)!.note, "n");
    final kept = (await reopened()).byId(id)!;
    expect((kept.title, kept.note), ("B", "n"));
  });

  test("removes bookmarks", () async {
    await bookmarks.add([_mark("a"), _mark("b")]);
    await bookmarks.remove([bookmarks.all.first.id]);
    expect(bookmarks.all.single.location, "b");
    expect((await reopened()).all.single.location, "b");
  });

  test(
    "folders take and give up bookmarks, and leave them when removed",
    () async {
      await bookmarks.createFolder(BookmarkKind.music, "F");
      final folder = bookmarks.foldersOf(BookmarkKind.music).single;
      expect(bookmarks.foldersOf(BookmarkKind.radio), isEmpty);
      await bookmarks.add([_mark("a")]);
      final id = bookmarks.all.single.id;

      await bookmarks.move([id], folder.id);
      expect((await reopened()).byId(id)!.folderId, folder.id);
      await bookmarks.move([id], null);
      expect(bookmarks.byId(id)!.folderId, isNull);

      await bookmarks.move([id], folder.id);
      await bookmarks.renameFolder(folder.id, "G");
      expect(
        (await reopened()).foldersOf(BookmarkKind.music).single.name,
        "G",
      );
      await bookmarks.removeFolder(folder.id);
      expect(bookmarks.foldersOf(BookmarkKind.music), isEmpty);
      expect(bookmarks.byId(id)!.folderId, isNull);
      final again = await reopened();
      expect(again.foldersOf(BookmarkKind.music), isEmpty);
      expect(again.byId(id)!.folderId, isNull);
    },
  );

  test("a folder of another kind cannot take a bookmark", () async {
    await bookmarks.createFolder(BookmarkKind.radio, "F");
    final folder = bookmarks.foldersOf(BookmarkKind.radio).single;
    await bookmarks.add([_mark("a"), _mark("b", folderId: folder.id)]);
    await bookmarks.move([bookmarks.all.first.id], folder.id);
    await bookmarks.move([bookmarks.all.first.id], 99);
    expect(bookmarks.all.map((b) => b.folderId), [null, null]);
    expect(store.marks.values.map((b) => b.folderId), [null, null]);
  });

  test("a store that opens late is read before it is written", () async {
    await store.addBookmark(_mark("a"));
    BookmarkStore? open;
    final late = Bookmarks(() => open);
    addTearDown(late.dispose);
    await late.load();
    await late.add([_mark("b")]);
    open = store;
    await late.add([_mark("a")]);
    expect(late.all.map((b) => b.location), ["a", "b"]);
    expect(store.marks, hasLength(1));
  });

  test("a store that throws is logged and the service keeps working", () async {
    final broken = _BrokenStore();
    final service = Bookmarks(() => broken);
    addTearDown(service.dispose);
    await service.load();
    await service.createFolder(BookmarkKind.music, "F");
    final folder = service.foldersOf(BookmarkKind.music).single;
    await service.add([_mark("a"), _mark("b")]);
    final [a, b] = service.all;
    expect(a.id, isNot(b.id));
    await service.edit(a.id, title: "A");
    await service.move([a.id], folder.id);
    await service.renameFolder(folder.id, "G");
    await service.remove([b.id]);
    expect(service.byId(a.id)!.title, "A");
    expect(service.byId(a.id)!.folderId, folder.id);
    expect(service.foldersOf(BookmarkKind.music).single.name, "G");
    await service.removeFolder(folder.id);
    expect(service.all.single.folderId, isNull);
    expect(broken.calls, greaterThan(0));
  });

  test("a folder the store did not take is not written as one", () async {
    BookmarkStore? open;
    final service = Bookmarks(() => open);
    addTearDown(service.dispose);
    await service.createFolder(BookmarkKind.music, "F");
    final folder = service.foldersOf(BookmarkKind.music).single;
    open = store;
    await service.add([_mark("a", folderId: folder.id)]);
    expect(service.all.single.folderId, folder.id);
    expect(store.marks.values.single.folderId, isNull);
  });

  test("a folder is listed once after a read that failed", () async {
    final flaky = _FlakyCache();
    final service = Bookmarks(() => flaky);
    addTearDown(service.dispose);
    await service.createFolder(BookmarkKind.music, "F");
    await service.load();
    expect(service.foldersOf(BookmarkKind.music).map((f) => f.name), ["F"]);
  });

  group("bookmarkKindOf", () {
    const server = "amped-source://s/item";

    test("a book is an audiobook before anything else", () {
      final sources = _Sources(
        books: {server},
        podcasts: {server},
        videos: {server},
      );
      expect(bookmarkKindOf(sources, server), BookmarkKind.audiobook);
    });

    test("then a podcast", () {
      final sources = _Sources(podcasts: {server}, videos: {server});
      expect(bookmarkKindOf(sources, server), BookmarkKind.podcast);
    });

    test("a source's item is video or music", () {
      expect(
        bookmarkKindOf(_Sources(videos: {server}), server),
        BookmarkKind.video,
      );
      expect(bookmarkKindOf(_Sources(), server), BookmarkKind.music);
      // Not by the extension of its item id.
      expect(
        bookmarkKindOf(_Sources(), "amped-source://s/a.mp4"),
        BookmarkKind.music,
      );
    });

    test("a web address without a video extension is radio", () {
      for (final location in [
        "http://radio.example.com/stream",
        "HTTPS://radio.example.com/live.mp3",
        "http://example.mp4/",
      ]) {
        expect(bookmarkKindOf(_Sources(), location), BookmarkKind.radio);
      }
    });

    test("a file or address with a video extension is video", () {
      for (final location in [
        "/m/film.MKV",
        "https://example.com/film.mp4",
        "https://example.com/film.mp4?session=1",
      ]) {
        expect(bookmarkKindOf(_Sources(), location), BookmarkKind.video);
      }
    });

    test("anything else is music", () {
      expect(bookmarkKindOf(_Sources(), "/m/song.mp3"), BookmarkKind.music);
      expect(bookmarkKindOf(_Sources(), "cdda://1"), BookmarkKind.music);
    });
  });

  test("an item's bookmarks are the item, then positions in order", () async {
    final bookmarks = Bookmarks(() => null);
    addTearDown(bookmarks.dispose);
    await bookmarks.add([
      _mark("/a.mp3", position: const Duration(seconds: 90)),
      _mark("/b.mp3"),
      _mark("/a.mp3", position: const Duration(seconds: 5)),
      _mark("/a.mp3"),
    ]);

    expect(
      bookmarks.forLocation("/a.mp3").map((b) => b.position?.inSeconds),
      [null, 5, 90],
    );
    expect(bookmarks.forLocation("/c.mp3"), isEmpty);
  });

  test("an address is matched without its login", () async {
    final bookmarks = Bookmarks(() => null);
    addTearDown(bookmarks.dispose);
    await bookmarks.add([_mark("smb://nas/music/a.mp3")]);

    for (final typed in [
      "smb://me:secret@nas/music/a.mp3",
      "smb://me@nas/music/a.mp3",
      "smb://nas/music/a.mp3",
    ]) {
      expect(bookmarks.forLocation(typed), hasLength(1), reason: typed);
    }
  });

  test("is loaded once load is done, even with no store", () async {
    final bookmarks = Bookmarks(() => null);
    addTearDown(bookmarks.dispose);
    expect(bookmarks.loaded, isFalse);
    var told = 0;
    bookmarks.addListener(() => told++);
    await bookmarks.load();
    expect(bookmarks.loaded, isTrue);
    expect(told, 1);
  });
}
