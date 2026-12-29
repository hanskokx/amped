import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";
import "package:sqlite3/sqlite3.dart";

void main() {
  late Directory folder;
  late String path;

  setUp(() {
    folder = Directory.systemTemp.createTempSync("records");
    path = "${folder.path}/tags.sqlite";
  });
  tearDown(() => folder.deleteSync(recursive: true));

  Map<String, List<Map<String, Object?>>> sample() => {
    "library": [
      {"path": "/music/a.mp3", "added_at": 1},
    ],
    "playlists": [
      {"id": 7, "name": "Road"},
    ],
    "playlist_items": [
      {
        "playlist_id": 7,
        "position": 0,
        "location": "/music/a.mp3",
        "title": "A",
        "duration_ms": 1000,
      },
    ],
    "ratings": [
      {"location": "/music/a.mp3", "rating": 4},
    ],
    "bookmark_folders": [
      {"id": 3, "name": "F", "kind": "music"},
    ],
    "bookmarks": [
      {
        "id": 9,
        "location": "/music/a.mp3",
        "title": "A",
        "kind": "track",
        "added_at": 5,
        "note": "",
        "folder_id": 3,
        "dirty": 1,
      },
    ],
  };

  List<Map<String, Object?>> rows(String table) {
    final db = sqlite3.open(path);
    try {
      return [
        for (final row in db.select("SELECT * FROM $table")) {...row},
      ];
    } finally {
      db.close();
    }
  }

  void execute(String sql) {
    sqlite3.open(path)
      ..execute(sql)
      ..close();
  }

  test("records round trip into an empty database", () {
    writeLibraryRecords(path, sample());

    final read = readLibraryRecords(path);

    expect(read["library"], sample()["library"]);
    expect(read["playlists"], sample()["playlists"]);
    expect(read["playlist_items"], sample()["playlist_items"]);
    expect(read["ratings"], sample()["ratings"]);
    expect(read["bookmark_folders"], sample()["bookmark_folders"]);
    expect(read["bookmarks"]!.single["folder_id"], 3);
  });

  test("write replaces rows and leaves tags and artwork", () {
    writeLibraryRecords(path, sample());
    execute("CREATE TABLE tags (path TEXT)");
    execute("INSERT INTO tags VALUES ('/x')");

    writeLibraryRecords(path, {"library": []});

    expect(rows("library"), isEmpty);
    expect(rows("playlists"), hasLength(1));
    expect(rows("tags"), hasLength(1));
  });

  test("bookmarks come in clean and pending removals are dropped", () {
    writeLibraryRecords(path, sample());
    execute("INSERT INTO bookmark_removals VALUES ('s', 'k', 'o')");

    writeLibraryRecords(path, sample());

    expect(rows("bookmark_removals"), isEmpty);
    expect(rows("bookmarks").single["dirty"], 0);
  });

  test("addresses are exported without credentials", () {
    writeLibraryRecords(path, {
      "playlists": [
        {"id": 1, "name": "P"},
      ],
      "playlist_items": [
        {
          "playlist_id": 1,
          "position": 0,
          "location": "https://u:secret@host/a.mp3",
          "title": "https://u:secret@host/a.mp3",
        },
      ],
    });

    expect("${readLibraryRecords(path)}", isNot(contains("secret")));
  });

  test("a bookmark's note is exported without credentials", () {
    writeLibraryRecords(path, {"bookmarks": []});
    final db = sqlite3.open(path)
      ..execute(
        "INSERT INTO bookmarks (id, location, title, kind, added_at, note) "
        "VALUES ('1', '/a.mp3', 'A', 'track', 1, "
        "'from http://u:secret@host/feed?token=secret part two')",
      );
    db.close();

    final note = readLibraryRecords(path)["bookmarks"]!.single["note"];

    expect(note, "from http://host/feed part two");
  });

  test("unknown columns are ignored and missing ones get defaults", () {
    writeLibraryRecords(path, {
      "bookmarks": [
        {
          "location": "/a",
          "title": "A",
          "kind": "track",
          "added_at": 1,
          "from_the_future": true,
        },
      ],
    });

    expect(rows("bookmarks").single["note"], "");
  });

  test("a missing database reads as empty tables", () {
    final read = readLibraryRecords(path);

    expect(read.values.every((table) => table.isEmpty), isTrue);
    expect(read.keys, contains("bookmarks"));
    expect(File(path).existsSync(), isFalse);
  });

  test("a write that fails leaves the old rows", () {
    writeLibraryRecords(path, sample());

    expect(
      () => writeLibraryRecords(path, {
        "library": [],
        "playlists": [
          {"id": 1, "name": null},
        ],
      }),
      throwsA(isA<SqliteException>()),
    );
    expect(rows("library"), hasLength(1));
    expect(rows("playlists").single["name"], "Road");
  });
}
