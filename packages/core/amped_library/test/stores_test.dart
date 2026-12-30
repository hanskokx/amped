import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart" show maxRating;
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";
import "package:sqlite3/sqlite3.dart";

class _Servers extends ChangeNotifier implements ServerRatings {
  final Map<String, int> stars = {"srv://a": 4};
  final List<(List<String>, int)> rated = [];

  @override
  bool keepsRatings(String location) => location.startsWith("srv://");

  @override
  int ratingOf(String location) => stars[location] ?? 0;

  @override
  Future<void> setRatings(Iterable<String> locations, int value) async {
    rated.add((locations.toList(), value));
    notifyListeners();
  }
}

/// A store whose every call throws.
class _Broken implements TagCache, PlaylistStore, RatingStore {
  @override
  Future<Map<String, int>> ratings() => Future.error("broken");

  @override
  Future<void> saveRatings(List<String> locations, int stars) =>
      Future.error("broken");

  @override
  Future<List<SavedPlaylist>> savedPlaylists() => Future.error("broken");

  @override
  Future<int> createPlaylist(String name, List<SavedPlaylistItem> items) =>
      Future.error("broken");

  @override
  Future<void> renamePlaylist(int id, String name) => Future.error("broken");

  @override
  Future<void> deletePlaylist(int id) => Future.error("broken");

  @override
  Future<void> setPlaylistItems(int id, List<SavedPlaylistItem> items) =>
      Future.error("broken");

  @override
  Future<Map<String, TrackTags>> lookup(List<String> paths) async => {};

  @override
  Future<void> store(List<TrackTags> tags) async {}

  @override
  Future<void> close() async {}
}

void main() {
  group("SqliteTagCache", () {
    late SqliteTagCache cache;
    setUp(() async => cache = await SqliteTagCache.open(":memory:"));
    tearDown(() => cache.close());

    test("keeps tags, with all their fields", () async {
      expect(await cache.lookup(const []), isEmpty);
      await cache.store(const []);
      await cache.store(const [
        TrackTags(
          "/m/a.mp3",
          artist: "Artist",
          album: "Album",
          title: "Title",
          trackNumber: 3,
          discNumber: 2,
          year: 1999,
          duration: Duration(seconds: 61),
          bitrate: 320,
          sampleRate: 44100,
          channels: 2,
          genres: ["Rock", "Pop"],
        ),
        TrackTags("/m/b.mp3"),
      ]);
      final found = await cache.lookup(["/m/a.mp3", "/m/b.mp3", "/m/c.mp3"]);
      expect(found.keys, unorderedEquals(["/m/a.mp3", "/m/b.mp3"]));
      final a = found["/m/a.mp3"]!;
      expect(a.genres, ["Rock", "Pop"]);
      expect(a.duration, const Duration(seconds: 61));
      expect([a.artist, a.album, a.title], ["Artist", "Album", "Title"]);
      expect([a.trackNumber, a.discNumber, a.year], [3, 2, 1999]);
      expect([a.bitrate, a.sampleRate, a.channels], [320, 44100, 2]);
      expect(found["/m/b.mp3"]!.genres, isEmpty);
      expect(found["/m/b.mp3"]!.duration, isNull);
    });

    test("looks up more paths than one query holds", () async {
      final tags = [for (var i = 0; i < 620; i++) TrackTags("/m/$i.mp3")];
      await cache.store(tags);
      final found = await cache.lookup([for (final t in tags) t.path]);
      expect(found, hasLength(620));
    });

    test("keeps the library in the order files were added", () async {
      expect(await cache.libraryPaths(), isEmpty);
      await cache.addToLibrary(const []);
      await cache.addToLibrary(["/a", "/b"]);
      await cache.addToLibrary(["/b", "/c"]);
      expect(await cache.libraryPaths(), ["/a", "/b", "/c"]);
      await cache.removeFromLibrary(const []);
      await cache.removeFromLibrary(["/b"]);
      expect(await cache.libraryPaths(), ["/a", "/c"]);
    });

    test("keeps progress by prefix", () async {
      await cache.saveProgress(
        "pod://1",
        const PlaybackProgress(Duration(seconds: 5), Duration(seconds: 50)),
      );
      await cache.saveProgress(
        "pod://2",
        const PlaybackProgress(
          Duration(seconds: 50),
          Duration(seconds: 50),
          finished: true,
        ),
      );
      await cache.saveProgress(
        "abs://3",
        const PlaybackProgress(Duration.zero, Duration.zero),
      );
      final pods = await cache.progressWithPrefix("pod://");
      expect(pods.keys, unorderedEquals(["pod://1", "pod://2"]));
      expect(pods["pod://1"]!.fraction, closeTo(0.1, 1e-9));
      expect(pods["pod://2"]!.finished, isTrue);
      expect(pods["pod://2"]!.fraction, 1);
      expect(
        (await cache.progressWithPrefix("abs://"))["abs://3"]!.fraction,
        0,
      );
      expect(
        const PlaybackProgress(Duration(seconds: 1), Duration(seconds: 2)),
        const PlaybackProgress(Duration(seconds: 1), Duration(seconds: 2)),
      );
      expect(
        const PlaybackProgress(
          Duration(seconds: 1),
          Duration(seconds: 2),
        ).hashCode,
        const PlaybackProgress(
          Duration(seconds: 1),
          Duration(seconds: 2),
        ).hashCode,
      );
    });

    test("keeps ratings, removing them with 0 stars", () async {
      expect(await cache.ratings(), isEmpty);
      await cache.saveRatings(const [], 3);
      await cache.saveRatings(["a", "b"], 3);
      await cache.saveRatings(["a"], 5);
      expect(await cache.ratings(), {"a": 5, "b": 3});
      await cache.saveRatings(["a"], 0);
      expect(await cache.ratings(), {"b": 3});
    });

    test("keeps saved playlists", () async {
      expect(await cache.savedPlaylists(), isEmpty);
      final id = await cache.createPlaylist("Mix", const [
        SavedPlaylistItem("/a.mp3", title: "A", duration: Duration(seconds: 3)),
        SavedPlaylistItem("/b.mp3"),
      ]);
      final other = await cache.createPlaylist("Other", const []);
      await cache.renamePlaylist(id, "Mixed");
      await cache.setPlaylistItems(other, const [SavedPlaylistItem("/c")]);
      final lists = await cache.savedPlaylists();
      expect(lists.map((p) => p.name), ["Mixed", "Other"]);
      expect(lists.first.items.first.duration, const Duration(seconds: 3));
      expect(lists.first.items.last.title, isNull);
      expect(lists.last.items.single.location, "/c");
      await cache.deletePlaylist(id);
      expect((await cache.savedPlaylists()).single.id, other);
    });

    test("keeps covers and play counts", () async {
      await cache.storeArtwork("/a", Uint8List.fromList([1]));
      await cache.storeArtwork("/a", Uint8List.fromList([2, 3]));
      expect(await cache.storedArtwork("/a"), [2, 3]);
      await cache.recordPlay(
        "/a",
        PlayKind.music,
        title: "T",
        artist: "A",
        album: "B",
        at: DateTime.utc(2020),
      );
      await cache.recordPlay("/a", PlayKind.music);
      final stat = (await cache.playStats()).single;
      expect(
        [stat.plays, stat.title, stat.artist, stat.album],
        [
          2,
          "T",
          "A",
          "B",
        ],
      );
    });

    test("fails once closed, and closing twice is fine", () async {
      await cache.close();
      await cache.close();
      await expectLater(
        cache.lookup(["/a"]),
        throwsA(isA<TagCacheException>()),
      );
      expect(const TagCacheException("x").toString(), contains("x"));
    });
  });

  group("artist names", () {
    Future<void> saveAndReplace(ArtistNameStore store) async {
      expect(await store.artistNames(), isEmpty);
      final earlier = DateTime.utc(2026);
      final later = DateTime.utc(2027);
      await store.saveArtistName("ac/dc", known: false, checkedAt: earlier);
      await store.saveArtistName("ac/dc", known: true, checkedAt: later);
      expect(await store.artistNames(), {
        "ac/dc": (known: true, checkedAt: later),
      });
    }

    test("are saved and replaced in memory", () async {
      await saveAndReplace(MemoryTagCache());
    });

    test("are saved, and kept when the tag schema changes", () async {
      final folder = await Directory.systemTemp.createTemp("amped_names");
      addTearDown(() => folder.delete(recursive: true));
      final path = "${folder.path}/tags.db";
      var cache = await SqliteTagCache.open(path);
      await saveAndReplace(cache);
      await cache.close();
      sqlite3.open(path)
        ..userVersion = 0
        ..close();
      cache = await SqliteTagCache.open(path);
      addTearDown(cache.close);
      expect((await cache.artistNames())["ac/dc"]?.known, isTrue);
    });
  });

  group("opening", () {
    test(
      "a file that is not a database throws, tryOpen returns null",
      () async {
        final dir = Directory.systemTemp.createTempSync("amped_cache");
        addTearDown(() => dir.deleteSync(recursive: true));
        final file = File("${dir.path}/sub/cache.db")
          ..createSync(recursive: true)
          ..writeAsStringSync("this is not a database at all, not even close");
        await expectLater(
          SqliteTagCache.open(file.path),
          throwsA(isA<TagCacheException>()),
        );
        expect(await SqliteTagCache.tryOpen(file.path), isNull);
      },
    );

    test("tryOpen makes the folder and keeps data between opens", () async {
      final dir = Directory.systemTemp.createTempSync("amped_cache");
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = "${dir.path}/deep/er/cache.db";
      final first = (await SqliteTagCache.tryOpen(path))!;
      await first.store(const [TrackTags("/x", title: "X")]);
      await first.close();
      final second = (await SqliteTagCache.tryOpen(path))!;
      expect((await second.lookup(["/x"]))["/x"]!.title, "X");
      await second.close();
      final memory = await SqliteTagCache.tryOpen(":memory:");
      expect(memory, isNotNull);
      await memory!.close();
    });

    test("the oldest rows go when the size limit is passed", () async {
      final cache = await SqliteTagCache.open(":memory:", maxBytes: 1);
      addTearDown(cache.close);
      await cache.addToLibrary(["/keep"]);
      await cache.store([
        for (var i = 0; i < 50; i++) TrackTags("/t/$i", title: "x" * 200),
        const TrackTags("/keep", title: "kept"),
      ]);
      final found = await cache.lookup(["/t/0", "/keep"]);
      expect(found.containsKey("/keep"), isTrue);
    });
  });

  group("MemoryTagCache", () {
    test("is a working store of everything", () async {
      final cache = MemoryTagCache();
      await cache.store(const [TrackTags("/a", title: "A")]);
      expect((await cache.lookup(["/a", "/b"])).keys, ["/a"]);
      expect(cache.lookups, ["/a", "/b"]);
      await cache.addToLibrary(["/a", "/b"]);
      await cache.removeFromLibrary(["/a"]);
      expect(await cache.libraryPaths(), ["/b"]);
      await cache.storeArtwork("/a", Uint8List.fromList([9]));
      expect(await cache.storedArtwork("/a"), [9]);
      await cache.saveProgress(
        "p/1",
        const PlaybackProgress(Duration.zero, Duration.zero),
      );
      expect(await cache.progressWithPrefix("p/"), hasLength(1));
      expect(await cache.progressWithPrefix("q/"), isEmpty);
      await cache.saveRatings(["a", "b"], 2);
      await cache.saveRatings(["a"], 0);
      expect(await cache.ratings(), {"b": 2});
      final id = await cache.createPlaylist("P", const []);
      await cache.renamePlaylist(id, "Q");
      await cache.setPlaylistItems(id, const [SavedPlaylistItem("/z")]);
      expect((await cache.savedPlaylists()).single.name, "Q");
      expect((await cache.savedPlaylists()).single.items, hasLength(1));
      await cache.deletePlaylist(id);
      expect(await cache.savedPlaylists(), isEmpty);
      await cache.recordPlay("/a", PlayKind.video);
      expect(await cache.playStats(), hasLength(1));
      await cache.close();
    });

    test("saved items compare by value", () {
      expect(
        const SavedPlaylistItem("/a", title: "t"),
        const SavedPlaylistItem("/a", title: "t"),
      );
      expect(
        const SavedPlaylistItem("/a").hashCode,
        const SavedPlaylistItem("/a").hashCode,
      );
      expect(
        const SavedPlaylistItem("/a"),
        isNot(const SavedPlaylistItem("/b")),
      );
    });
  });

  group("SavedPlaylists", () {
    SavedPlaylistItem item(String location) => SavedPlaylistItem(location);

    test("without a database, playlists live in memory", () async {
      final playlists = SavedPlaylists();
      var changes = 0;
      playlists.addListener(() => changes++);
      await playlists.open(_Plain());
      final a = await playlists.create("A", [item("1"), item("2")]);
      final b = await playlists.create("B", const []);
      expect(a.id, isNot(b.id));
      expect(playlists.playlists, hasLength(2));
      expect(playlists.byId(a.id)!.name, "A");
      expect(playlists.byId(999), isNull);
      expect(changes, greaterThan(0));
      playlists.dispose();
    });

    test("edits, arranges and persists", () async {
      final store = MemoryTagCache();
      final playlists = SavedPlaylists();
      await playlists.open(store);
      final p = await playlists.create("P", [
        item("a"),
        item("b"),
        item("c"),
        item("d"),
      ]);
      List<String> names() =>
          playlists.byId(p.id)!.items.map((i) => i.location).toList();

      await playlists.rename(p.id, "Renamed");
      await playlists.rename(12345, "Nope");
      expect(playlists.byId(p.id)!.name, "Renamed");

      await playlists.append(p.id, ["e"]);
      await playlists.appendItems(p.id, [item("f")]);
      await playlists.append(12345, ["z"]);
      expect(names(), ["a", "b", "c", "d", "e", "f"]);

      await playlists.removeAt(p.id, [0, 99]);
      await playlists.removeAt(12345, [0]);
      expect(names(), ["b", "c", "d", "e", "f"]);

      await playlists.move(p.id, [0], 3);
      expect(names(), ["c", "d", "b", "e", "f"]);
      await playlists.move(p.id, [4], 0);
      expect(names(), ["f", "c", "d", "b", "e"]);
      await playlists.move(p.id, [99], 0);
      await playlists.move(p.id, [0], 0);
      await playlists.move(12345, [0], 0);
      expect(names(), ["f", "c", "d", "b", "e"]);

      await playlists.nudge(p.id, [1], -1);
      expect(names(), ["c", "f", "d", "b", "e"]);
      await playlists.nudge(p.id, [0, 1], 1);
      expect(names(), ["d", "c", "f", "b", "e"]);
      await playlists.nudge(p.id, const [], 1);

      expect(store.playlists[p.id]!.items.first.location, "d");

      final copy = await playlists.duplicate(p.id, "Copy");
      expect(copy!.items, hasLength(5));
      expect(await playlists.duplicate(12345, "x"), isNull);

      await playlists.delete(p.id);
      expect(playlists.byId(p.id), isNull);

      final again = SavedPlaylists();
      await again.open(store);
      expect(again.playlists.single.name, "Copy");
      again.dispose();
      await playlists.create("after dispose", const []);
      playlists.dispose();
      await playlists.create("late", const []);
    });

    test("a broken store never throws", () async {
      final playlists = SavedPlaylists();
      await playlists.open(_Broken());
      expect(playlists.playlists, isEmpty);
      final p = await playlists.create("P", [item("a")]);
      await playlists.rename(p.id, "Q");
      await playlists.appendItems(p.id, [item("b")]);
      await playlists.delete(p.id);
      expect(playlists.playlists, isEmpty);
    });

    test("exports and imports every format", () async {
      final dir = Directory.systemTemp.createTempSync("amped_pl");
      addTearDown(() => dir.deleteSync(recursive: true));
      final playlists = SavedPlaylists();
      final p = await playlists.create("P", const [
        SavedPlaylistItem(
          "/a.mp3",
          title: "Song A",
          duration: Duration(seconds: 90),
        ),
        SavedPlaylistItem("http://radio/stream", title: "Radio"),
        SavedPlaylistItem("/b.mp3"),
      ]);
      expect(
        SavedPlaylists.format(p, extension: "m3u"),
        "#EXTM3U\n#EXTINF:90,Song A\n/a.mp3\n#EXTINF:-1,Radio\n"
        "http://radio/stream\n/b.mp3\n",
      );
      expect(
        SavedPlaylists.format(p, extension: "m3u8"),
        startsWith("\u{feff}#EXTM3U"),
      );
      final pls = SavedPlaylists.format(p, extension: "pls");
      expect(pls, contains("File1=/a.mp3\r\nTitle1=Song A\r\nLength1=90"));
      expect(pls, contains("Length2=-1"));
      expect(pls, contains("NumberOfEntries=3"));

      for (final ext in ["m3u", "m3u8", "pls"]) {
        final path = "${dir.path}/My Mix.$ext";
        await playlists.export(p, path);
        final imported = (await playlists.import(path))!;
        expect(imported.name, "My Mix");
        expect(imported.items.first.location, "/a.mp3");
        expect(imported.items.first.title, "Song A");
        expect(imported.items.first.duration, const Duration(seconds: 90));
      }
      final empty = File("${dir.path}/empty.m3u")
        ..writeAsStringSync("#EXTM3U\n");
      expect(await playlists.import(empty.path), isNull);
      final bare = File("${dir.path}/noext")..writeAsStringSync("/x.mp3\n");
      expect((await playlists.import(bare.path))!.name, "noext");
    });
  });

  group("Ratings", () {
    test("keeps ratings in the store and loads them back", () async {
      final store = MemoryTagCache();
      final ratings = Ratings(() => store);
      var changes = 0;
      ratings.addListener(() => changes++);
      await ratings.load();
      await ratings.rate(["/a", "/b", "/a"], 4);
      await ratings.rate(["/b"], 99);
      expect(ratings.ratingOf("/a"), 4);
      expect(ratings.ratingOf("/b"), maxRating);
      expect(ratings.ratingOf("/none"), 0);
      await ratings.rate(["/a"], -3);
      expect(ratings.ratingOf("/a"), 0);
      expect(store.stars, {"/b": maxRating});
      expect(changes, greaterThan(0));

      final fresh = Ratings(() => store);
      await fresh.load();
      expect(fresh.ratingOf("/b"), maxRating);
      fresh.dispose();
      ratings.dispose();
      await ratings.rate(["/c"], 2);
    });

    test("a server that keeps ratings gets its own", () async {
      final store = MemoryTagCache();
      final servers = _Servers();
      final ratings = Ratings(() => store, servers: servers);
      expect(ratings.ratingOf("srv://a"), 4);
      await ratings.rate(["srv://a", "/local"], 2);
      expect(servers.rated.single.$1, ["srv://a"]);
      expect(servers.rated.single.$2, 2);
      expect(store.stars, {"/local": 2});
      ratings.dispose();
    });

    test("a missing or broken store never throws", () async {
      final none = Ratings(() => null);
      await none.load();
      await none.rate(["/a"], 3);
      expect(none.ratingOf("/a"), 3);
      final broken = Ratings(() => _Broken());
      await broken.load();
      await broken.rate(["/a"], 3);
      expect(broken.ratingOf("/a"), 3);
    });
  });
}

/// A cache that holds no playlists.
class _Plain implements TagCache {
  @override
  Future<Map<String, TrackTags>> lookup(List<String> paths) async => {};

  @override
  Future<void> store(List<TrackTags> tags) async {}

  @override
  Future<void> close() async {}
}
