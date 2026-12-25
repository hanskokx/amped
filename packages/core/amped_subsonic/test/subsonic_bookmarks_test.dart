import "dart:convert";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_subsonic/amped_subsonic.dart";
import "package:test/test.dart";

/// A bookmark as Navidrome's published source words it. It leaves out a
/// position of 0.
Map<String, Object?> _entry(String id, int? position, [String comment = ""]) =>
    {
      "entry": {"id": id, "title": "Song $id", "type": "music"},
      "position": ?position,
      "username": "alice",
      "comment": comment,
      "created": "2026-12-01T10:00:00Z",
      "changed": "2026-12-01T10:00:00Z",
    };

void main() {
  late HttpServer http;
  late List<Uri> requests;

  /// What `getBookmarks` answers with, inside `subsonic-response`.
  late Map<String, Object?> listing;

  /// What `getSong` answers with; null when it is not found.
  Map<String, Object?>? song;

  /// The whole body it answers with instead, when set.
  String? raw;
  late SubsonicRemote remote;

  setUp(() async {
    requests = [];
    raw = null;
    listing = {"status": "ok", "bookmarks": <String, Object?>{}};
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      requests.add(request.uri);
      final reads = request.uri.path == "/rest/getBookmarks";
      request.response.write(
        reads && raw != null
            ? raw
            : jsonEncode({
                "subsonic-response": switch (request.uri.path) {
                  "/rest/getBookmarks" => listing,
                  "/rest/getSong" when song == null => {
                    "status": "failed",
                    "error": {"code": 70, "message": "data not found"},
                  },
                  "/rest/getSong" => {"status": "ok", "song": song},
                  _ => {"status": "ok"},
                },
              }),
      );
      await request.response.close();
    });
    remote = SubsonicRemote(
      SourceConnection(
        id: "nav",
        server: "http://127.0.0.1:${http.port}",
        user: "alice",
      ),
      "secret",
    );
  });

  tearDown(() async {
    remote.close();
    await http.close(force: true);
  });

  void list(List<Object?> bookmarks) => listing = {
    "status": "ok",
    "bookmarks": {"bookmark": bookmarks},
  };

  Iterable<Uri> calls(String method) =>
      requests.where((uri) => uri.path == "/rest/$method");

  test("reads songs, positions and comments", () async {
    list([_entry("s1", 83500, "the solo"), _entry("s2", null)]);

    final [first, second] = await remote.bookmarks();

    expect(first.key, "s1@83500");
    expect(first.itemId, "s1");
    expect(first.position, const Duration(milliseconds: 83500));
    expect(first.title, "Song s1");
    expect(first.note, "the solo");
    expect(second.key, "s2@0");
    expect(second.position, Duration.zero);
    expect(second.note, "");
    expect(remote.unplacedKeys, isEmpty);
  });

  test("no bookmarks is an empty list", () async {
    expect(await remote.bookmarks(), isEmpty);
    list([]);
    expect(await remote.bookmarks(), isEmpty);
  });

  test("a failed status throws", () async {
    listing = {
      "status": "failed",
      "error": {"code": 0, "message": "Database is locked"},
    };
    await expectLater(remote.bookmarks(), throwsA(isA<SubsonicException>()));
  });

  test("an answer that is not a list of bookmarks throws", () async {
    for (final body in ["", "<html></html>", "{}"]) {
      raw = body;
      await expectLater(
        remote.bookmarks(),
        throwsA(isA<SubsonicException>()),
        reason: body,
      );
    }
    raw = null;
    for (final answer in <Map<String, Object?>>[
      {"status": "ok"},
      {"status": "ok", "bookmarks": null},
      {"status": "ok", "bookmarks": <Object?>[]},
      {
        "status": "ok",
        "bookmarks": {"bookmark": "none"},
      },
      {
        "status": "ok",
        "bookmarks": {"bookmark": null},
      },
    ]) {
      listing = answer;
      await expectLater(
        remote.bookmarks(),
        throwsA(isA<SubsonicException>()),
        reason: "$answer",
      );
    }
  });

  test("one bookmark that can't be read throws, not hides it", () async {
    for (final odd in <Object?>[
      "odd",
      {"position": 5},
      {"entry": <String, Object?>{}, "position": 5},
      {..._entry("s2", 5), "position": "soon"},
      {..._entry("s2", 5), "position": null},
      {..._entry("s2", 5), "position": -5},
    ]) {
      list([_entry("s1", 1000), odd]);
      await expectLater(
        remote.bookmarks(),
        throwsA(isA<SubsonicException>()),
        reason: "$odd",
      );
    }
  });

  test("put sends id, position and comment", () async {
    final key = await remote.putBookmark(
      "s1",
      const Duration(milliseconds: 83500),
      title: "Song",
      note: "the solo & more",
    );

    expect(key, "s1@83500");
    final sent = calls("createBookmark").single.queryParameters;
    expect(sent["id"], "s1");
    expect(sent["position"], "83500");
    expect(sent["comment"], "the solo & more");
  });

  test("delete sends the id", () async {
    list([_entry("a@b", 83500)]);

    await remote.deleteBookmark("a@b@83500");

    expect(calls("deleteBookmark").single.queryParameters["id"], "a@b");
  });

  test("delete leaves a bookmark that moved since", () async {
    list([_entry("s1", 90000)]);

    await remote.deleteBookmark("s1@83500");

    expect(calls("deleteBookmark"), isEmpty);
  });

  test("delete sends nothing when the bookmarks can't be read", () async {
    raw = "";
    await expectLater(
      remote.deleteBookmark("s1@83500"),
      throwsA(isA<SubsonicException>()),
    );
    expect(calls("deleteBookmark"), isEmpty);
  });

  test("says whether the server still has a song", () async {
    song = {"id": "s1", "title": "Song"};
    expect(await remote.hasItem("s1"), isTrue);
    expect(calls("getSong").single.queryParameters["id"], "s1");
    song = {"id": "s2"};
    expect(await remote.hasItem("s1"), isFalse);
    song = null;
    await expectLater(remote.hasItem("s1"), throwsA(isA<SubsonicException>()));
  });

  test("the owner is the server and user", () {
    expect(remote.bookmarksOwner, "http://127.0.0.1:${http.port} alice");
  });

  test("a song takes one bookmark", () async {
    expect(remote.onePerItem, isTrue);
    expect(await remote.bookmarksItem("s1"), isTrue);
  });
}
