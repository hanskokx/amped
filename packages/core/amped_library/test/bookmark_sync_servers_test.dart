import "dart:convert";
import "dart:io";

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

/// Bookmark sync through the clients of both servers, against stand-ins on
/// this machine that keep bookmarks as the servers' published sources do.
void main() {
  late HttpServer http;
  late LibrarySourceManager sources;
  late Bookmarks bookmarks;
  late BookmarkSync sync;

  /// The stand-ins' bookmarks: comments by song and milliseconds, and titles
  /// by the time in the book.
  late Map<String, (int, String)> songs;
  late Map<num, String> book;

  Future<Object?> answer(HttpRequest request) async {
    final path = request.uri.path;
    final query = request.uri.queryParameters;
    if (path.startsWith("/rest/")) {
      final id = query["id"];
      if (path.endsWith("/createBookmark")) {
        songs[id!] = (int.parse(query["position"]!), query["comment"] ?? "");
      } else if (path.endsWith("/deleteBookmark")) {
        songs.remove(id);
      }
      return {
        "subsonic-response": {
          "status": "ok",
          if (path.endsWith("/getSong")) "song": {"id": id},
          if (path.endsWith("/getBookmarks"))
            "bookmarks": {
              if (songs.isNotEmpty)
                "bookmark": [
                  for (final MapEntry(key: song, value: (position, comment))
                      in songs.entries)
                    {
                      "entry": {"id": song, "title": "Song $song"},
                      "position": position,
                      "comment": comment,
                    },
                ],
            },
        },
      };
    }
    if (path == "/api/me") {
      return {
        "id": "user1",
        "bookmarks": [
          for (final MapEntry(key: time, value: title) in book.entries)
            {"libraryItemId": "b1", "time": time, "title": title},
        ],
      };
    }
    if (path == "/api/items/b1") {
      return {
        "mediaType": "book",
        "media": {
          "audioFiles": [
            {"ino": "f1", "index": 1, "duration": 100},
            {"ino": "f2", "index": 2, "duration": 100},
          ],
        },
      };
    }
    if (path.startsWith("/api/me/item/b1/bookmark")) {
      if (request.method == "DELETE") {
        book.remove(num.parse(path.split("/").last));
        return null;
      }
      final sent = jsonDecode(
        await utf8.decoder.bind(request).join(),
      ) as Map<String, dynamic>;
      book[sent["time"] as num] = sent["title"] as String;
      return sent;
    }
    return const {"libraries": <Object?>[]};
  }

  setUp(() async {
    songs = {};
    book = {};
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      final body = await answer(request);
      request.response.write(body == null ? "OK" : jsonEncode(body));
      await request.response.close();
    });
    sources = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: _Logins(),
    );
    final cache = await SqliteTagCache.open(":memory:");
    addTearDown(cache.close);
    bookmarks = Bookmarks(() => cache, sources: sources);
    sync = BookmarkSync(bookmarks, sources);
  });
  tearDown(() async {
    sync.dispose();
    bookmarks.dispose();
    sources.dispose();
    await http.close(force: true);
  });

  Bookmark mark(
    String id,
    String item,
    int second, {
    String note = "",
    int day = 1,
  }) => Bookmark(
    location: SourceLocation.build(id, item),
    title: "Mine",
    kind: BookmarkKind.music,
    added: DateTime(2026, 1, day),
    position: Duration(seconds: second),
    note: note,
  );

  test(
    "Subsonic: adding, editing and removing on both sides",
    () async {
      final id = (await sources.addNavidrome(
        name: "Music",
        server: "http://127.0.0.1:${http.port}",
        user: "u",
        password: "p",
      )).id;
      await bookmarks.add([
        mark(id, "s1", 5, note: "N"),
        mark(id, "s2", 5),
        mark(id, "s3", 5),
      ]);
      await sync.sync(id);
      expect(songs, {"s1": (5000, "N"), "s2": (5000, ""), "s3": (5000, "")});

      int idOf(String item) => bookmarks.all
          .singleWhere((b) => b.location == SourceLocation.build(id, item))
          .id;
      await bookmarks.edit(idOf("s1"), note: "Edited");
      await bookmarks.remove([idOf("s2")]);
      songs
        ..remove("s3")
        ..["s4"] = (7250, "Theirs");
      await sync.sync(id);
      expect(songs, {"s1": (5000, "Edited"), "s4": (7250, "Theirs")});
      expect(bookmarks.all.map((b) => (b.title, b.note)), [
        ("Mine", "Edited"),
        ("Song s4", "Theirs"),
      ]);

      songs["s1"] = (9000, "");
      await sync.sync(id);
      final [old, _, added] = bookmarks.all;
      expect((old.note, old.isHeld), ("Edited", true));
      expect(added.position, const Duration(seconds: 9));
      expect(added.remoteKey, "s1@9000");
    },
  );

  test("Audiobookshelf: adding, renaming and removing on both sides", () async {
    final id = (await sources.addAudiobookshelf(
      name: "Books",
      server: "http://127.0.0.1:${http.port}",
      token: "t",
    )).id;
    await bookmarks.add([
      mark(id, "b1|f1", 5, note: "Only here"),
      mark(id, "b1|f2", 5),
      mark(id, "b1|f2", 9),
    ]);
    await sync.sync(id);
    expect(book, {5: "Mine", 105: "Mine", 109: "Mine"});

    final [first, second, _] = bookmarks.all;
    await bookmarks.edit(first.id, title: "Edited");
    await bookmarks.remove([second.id]);
    book
      ..remove(109)
      ..[150] = "Theirs"
      // Past the end of the book.
      ..[900] = "Lost";
    await sync.sync(id);
    expect(book, {5: "Edited", 150: "Theirs", 900: "Lost"});
    final [kept, added] = bookmarks.all;
    expect((kept.title, kept.note), ("Edited", "Only here"));
    expect(added.location, SourceLocation.build(id, "b1|f2"));
    expect(added.position, const Duration(seconds: 50));
    expect((added.title, added.kind), ("Theirs", BookmarkKind.audiobook));
  });
}
