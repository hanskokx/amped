import "dart:convert";
import "dart:io";

import "package:amped_audiobookshelf/amped_audiobookshelf.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:test/test.dart";

/// A book of 200.5 and 100 seconds, and a file between them that the server
/// leaves out of it.
Map<String, Object?> _book({num first = 200.5}) => {
  "id": "book1",
  "mediaType": "book",
  "media": {
    "audioFiles": [
      {
        "ino": "f2",
        "index": 3,
        "duration": 100,
        "metadata": {"ext": ".m4b"},
      },
      {"ino": "out", "index": 2, "duration": 50, "exclude": true},
      {"ino": "f1", "index": 1, "duration": first},
    ],
  },
};

Map<String, Object?> _mark(String item, Object? time, [String title = "T"]) => {
  "libraryItemId": item,
  "title": title,
  "time": time,
  "createdAt": 1764583200000,
};

void main() {
  late HttpServer http;

  /// What was sent to change something: method, path and body.
  late List<(String, String, Object?)> changes;

  /// What `/api/me` answers with.
  late Object? me;
  late int meStatus;
  late Map<String, Object?> items;

  /// What a new bookmark is answered with; null echoes it as the server does.
  Object? created;
  late AudiobookshelfRemote remote;

  setUp(() async {
    changes = [];
    me = {"id": "u", "bookmarks": <Object?>[]};
    meStatus = 200;
    created = null;
    items = {
      "book1": _book(),
      "pod": {
        "id": "pod",
        "mediaType": "podcast",
        "media": {
          "episodes": [
            {
              "id": "e1",
              "audioFile": {"ino": "i1", "duration": 60},
            },
          ],
        },
      },
    };
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      final path = request.uri.path;
      final response = request.response;
      if (request.method != "GET") {
        final text = await utf8.decoder.bind(request).join();
        final body = jsonDecode(text) as Map<String, dynamic>;
        changes.add((request.method, path, body));
        response.write(
          request.method == "DELETE"
              ? "OK"
              : jsonEncode(
                  created ?? {"libraryItemId": path.split("/")[4], ...body},
                ),
        );
      } else if (path == "/api/me") {
        response
          ..statusCode = meStatus
          ..write(me is String ? me : jsonEncode(me));
      } else {
        final item = items[path.split("/").last];
        if (item == null) {
          response
            ..statusCode = 404
            ..write("Not Found");
        } else {
          response.write(jsonEncode(item));
        }
      }
      await response.close();
    });
    remote = AudiobookshelfRemote(
      SourceConnection(
        id: "abs",
        server: "http://127.0.0.1:${http.port}",
        user: "",
      ),
      "token",
    );
  });

  tearDown(() async {
    remote.close();
    await http.close(force: true);
  });

  void list(List<Object?> bookmarks) =>
      me = {"id": "u", "bookmarks": bookmarks};

  test("a time in the second file becomes that file and the position in "
      "it", () async {
    list([
      _mark("book1", 225, "The duel"),
      _mark("book1", 12.25),
      _mark("book1", 200.5),
    ]);

    final [second, first, edge] = await remote.bookmarks();

    // The id is the one the library names the file with.
    expect(second.itemId, "book1|f2.m4b");
    expect(second.position, const Duration(milliseconds: 24500));
    expect(second.key, "book1@225");
    expect(second.title, "The duel");
    expect(second.note, "");
    expect(first.itemId, "book1|f1");
    expect(first.position, const Duration(milliseconds: 12250));
    expect(first.key, "book1@12.25");
    expect(edge.itemId, "book1|f2.m4b");
    expect(edge.position, Duration.zero);
    expect(remote.unplacedKeys, isEmpty);
  });

  test("no bookmarks is an empty list", () async {
    expect(await remote.bookmarks(), isEmpty);
  });

  test("a put adds the lengths of the files before", () async {
    final key = await remote.putBookmark(
      "book1|f2.m4b",
      const Duration(milliseconds: 24500),
      title: "The duel",
      note: "not stored there",
    );

    expect(key, "book1@225");
    final (method, path, body) = changes.single;
    expect((method, path), ("POST", "/api/me/item/book1/bookmark"));
    expect(body, {"time": 225, "title": "The duel"});
  });

  test("a put reads back as the same item, position and key", () async {
    const position = Duration(milliseconds: 25123);
    final key = await remote.putBookmark(
      "book1|f2.m4b",
      position,
      title: "T",
      note: "",
    );
    list([_mark("book1", (changes.single.$3! as Map)["time"])]);

    final read = (await remote.bookmarks()).single;
    expect(read.key, key);
    expect(read.itemId, "book1|f2.m4b");
    expect(read.position, position);
  });

  test("a put outside the file is not sent", () async {
    for (final (id, seconds) in [("ghost", 1), ("out", 1), ("f1", 201)]) {
      await expectLater(
        remote.putBookmark(
          "book1|$id",
          Duration(seconds: seconds),
          title: "T",
          note: "",
        ),
        throwsA(isA<SourceException>()),
        reason: id,
      );
    }
    expect(changes, isEmpty);
  });

  test("a bookmark is renamed at the exact time in its key", () async {
    list([_mark("book1", 12.3456789)]);
    final read = (await remote.bookmarks()).single;
    final key = await remote.putBookmark(
      read.itemId,
      read.position,
      title: "New",
      note: "",
      key: read.key,
    );
    expect(key, read.key);
    expect(changes.single.$3, {"time": 12.3456789, "title": "New"});
  });

  test("a key without a time leaves the position to say it", () async {
    await remote.putBookmark(
      "book1|f1",
      const Duration(seconds: 5),
      title: "New",
      note: "",
      key: "book1@odd",
    );
    expect(changes.single.$3, {"time": 5, "title": "New"});
  });

  test("the owner is the server's user, whatever the token", () async {
    await remote.bookmarks();
    expect(remote.bookmarksOwner, "http://127.0.0.1:${http.port} u");
  });

  test("whether an item is there is asked each time", () async {
    expect(await remote.hasItem("book1|f1"), isTrue);
    items.remove("book1");
    await expectLater(
      remote.hasItem("book1|f1"),
      throwsA(isA<SourceException>()),
    );
  });

  test("a put that is not answered with the bookmark throws", () async {
    created = "<html>Sign in</html>";
    await expectLater(
      remote.putBookmark("book1|f1", Duration.zero, title: "T", note: ""),
      throwsA(isA<SourceException>()),
    );
  });

  test("delete sends the server's own time back", () async {
    list([_mark("book1", 225), _mark("book1", 12.3456789)]);

    await remote.deleteBookmark("book1@12.3456789");

    final (method, path, _) = changes.single;
    expect(method, "DELETE");
    expect(path, "/api/me/item/book1/bookmark/12.3456789");
  });

  test("delete does nothing when the bookmark is gone", () async {
    list([_mark("book1", 225)]);
    await remote.deleteBookmark("book1@226");
    expect(changes, isEmpty);
  });

  test("delete sends nothing when the bookmarks can't be read", () async {
    me = "";
    await expectLater(
      remote.deleteBookmark("book1@225"),
      throwsA(isA<SourceException>()),
    );
    expect(changes, isEmpty);
  });

  test("a podcast episode is not bookmarkable", () async {
    expect(remote.onePerItem, isFalse);
    expect(await remote.bookmarksItem("pod|i1"), isFalse);
    expect(await remote.bookmarksItem("book1|f2.m4b"), isTrue);
    await expectLater(
      remote.putBookmark("pod|i1", Duration.zero, title: "T", note: ""),
      throwsA(isA<SourceException>()),
    );
    expect(changes, isEmpty);
  });

  test("a time past the end is left out", () async {
    list([_mark("book1", 300.5), _mark("book1", 10), _mark("book1", -1)]);

    final read = await remote.bookmarks();

    expect(read.single.key, "book1@10");
    expect(remote.unplacedKeys, {"book1@300.5", "book1@-1"});
  });

  test("bookmarks of an item that can't be read are left out", () async {
    items["odd"] = ["odd"];
    list([
      _mark("gone", 5),
      _mark("odd", 5),
      _mark("pod", 5),
      _mark("book1", "7"),
      _mark("book1", 10),
    ]);

    expect((await remote.bookmarks()).single.key, "book1@10");
    expect(remote.unplacedKeys, {"gone@5", "odd@5", "pod@5", "book1@7"});

    list([]);
    await remote.bookmarks();
    expect(remote.unplacedKeys, isEmpty);
  });

  test("a book whose files changed is read anew", () async {
    list([_mark("book1", 225)]);
    await remote.bookmarks();
    items["book1"] = _book(first: 220);

    final read = (await remote.bookmarks()).single;

    expect(read.position, const Duration(seconds: 5));
  });

  test("an error throws", () async {
    for (final status in [401, 404, 500]) {
      meStatus = status;
      await expectLater(
        remote.bookmarks(),
        throwsA(isA<SourceException>()),
        reason: "$status",
      );
    }
    meStatus = 200;
    for (final answer in <Object?>[
      "",
      "<html></html>",
      <Object?>[],
      <String, Object?>{},
      {"bookmarks": <Object?>[]},
      {"id": "", "bookmarks": <Object?>[]},
      {"id": "u", "bookmarks": null},
      {"id": "u", "bookmarks": <String, Object?>{}},
      {
        "id": "u",
        "bookmarks": [_mark("book1", 10), "odd"],
      },
      {
        "id": "u",
        "bookmarks": [
          _mark("book1", 10),
          {"time": 5},
        ],
      },
      {
        "id": "u",
        "bookmarks": [_mark("book1", null)],
      },
    ]) {
      me = answer;
      await expectLater(
        remote.bookmarks(),
        throwsA(isA<SourceException>()),
        reason: "$answer",
      );
    }
  });
}
