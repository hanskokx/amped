import "dart:convert";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";

Bookmark _mark(String location, {String title = "T", String? origin}) =>
    Bookmark(
      location: location,
      title: title,
      kind: BookmarkKind.music,
      added: DateTime(2026),
      origin: origin,
    );

BookmarkFile _file(
  List<Bookmark> bookmarks, {
  Map<String, BookmarkSourceRef> sources = const {},
}) => BookmarkFile(sources: sources, folders: const [], bookmarks: bookmarks);

/// The location [location] has once written and read.
String _written(String location) =>
    BookmarkFile.decode(_file([_mark(location)]).encode())!
        .bookmarks
        .single
        .location;

void main() {
  test("round trip keeps every field", () {
    final added = DateTime(2026, 5, 4, 3, 2, 1, 7);
    final text = BookmarkFile(
      sources: const {
        "plex-1": BookmarkSourceRef(type: "plex", server: "http://nas:32400"),
      },
      folders: const [BookmarkFolder(4, "Später", BookmarkKind.audiobook)],
      bookmarks: [
        Bookmark(
          id: 9,
          location: "amped-source://plex-1/42",
          title: "Title",
          kind: BookmarkKind.audiobook,
          added: added,
          artist: "Artist",
          duration: const Duration(milliseconds: 90001),
          position: const Duration(milliseconds: 5002),
          note: "a note",
          folderId: 4,
          origin: "plex|http://nas:32400",
        ),
        _mark("/m/what?token=a.mp3"),
      ],
    ).encode();

    final file = BookmarkFile.decode(text)!;
    final source = file.sources["plex-1"]!;
    expect((source.type, source.server), ("plex", "http://nas:32400"));
    final folder = file.folders.single;
    expect(
      (folder.id, folder.name, folder.kind),
      (
        4,
        "Später",
        BookmarkKind.audiobook,
      ),
    );
    final read = file.bookmarks.first;
    expect(read.location, "amped-source://plex-1/42");
    expect(read.title, "Title");
    expect(read.kind, BookmarkKind.audiobook);
    expect(read.added, added);
    expect(read.artist, "Artist");
    expect(read.duration, const Duration(milliseconds: 90001));
    expect(read.position, const Duration(milliseconds: 5002));
    expect(read.note, "a note");
    expect(read.folderId, 4);
    expect(read.origin, "plex|http://nas:32400");

    final bare = file.bookmarks.last;
    expect(bare.location, "/m/what?token=a.mp3");
    expect(
      (bare.artist, bare.duration, bare.position, bare.note),
      (null, null, null, ""),
    );
    expect((bare.folderId, bare.origin), (null, null));
  });

  test("the time added is written in UTC", () {
    final added = DateTime(2026, 5, 4, 3);
    final json = jsonDecode(
      _file([
        Bookmark(
          location: "a",
          title: "T",
          kind: BookmarkKind.music,
          added: added,
        ),
      ]).encode(),
    ) as Map<String, dynamic>;
    final written = (json["bookmarks"] as List).single as Map<String, dynamic>;
    expect(json["amped_bookmarks"], 1);
    expect(written["added"], added.toUtc().toIso8601String());
  });

  group("no user, password or token is written", () {
    test("in a location", () {
      expect(
        _written("https://u:p@host/a.mp3?token=x"),
        "https://host/a.mp3",
      );
      expect(
        _written(
          "https://host/a.mp3?id=5&u=me&t=1&s=2&p=3&api_key=4&X-Plex-Token=5&"
          "x-plex-token=6&access_token=7&b=%20c#at",
        ),
        "https://host/a.mp3?id=5&b=%20c#at",
      );
      expect(
        _written("https://host/rest/stream?u=me&t=1&s=2&id=5"),
        "https://host/rest/stream?id=5",
      );
      expect(_written("https://host/a?u=5"), "https://host/a?u=5");
      expect(_written("smb://me@nas/m/a@b.mp3"), "smb://nas/m/a@b.mp3");
    });

    test("in an episode's address inside a source's location", () {
      expect(
        SourceLocation.parse(
          _written(
            SourceLocation.build(
              "podcast-1",
              "https://u:p@host/e.mp3?token=x&id=5",
            ),
          ),
        ),
        (sourceId: "podcast-1", itemId: "https://host/e.mp3?id=5"),
      );
    });

    test("in a title that is the address", () {
      final text = _file([
        _mark(
          "https://host/a?token=x",
          title: "https://u:secret@host/a?token=secret",
        ),
      ]).encode();
      expect(text, isNot(contains("secret")));
    });

    test("in any parameter that is known to carry one", () {
      for (final name in [
        "auth",
        "key",
        "sig",
        "Signature",
        "jwt",
        "access_token",
        "X-Amz-Signature",
        "x-amz-credential",
        "X-Goog-Signature",
        "%6Bey",
      ]) {
        for (final (address, kept) in [
          ("https://host/a?id=5&$name=secret#at", "https://host/a?id=5#at"),
          ("https://host/a?$name=secret&id=5", "https://host/a?id=5"),
          ("https://host/a?id=5?$name=secret", "https://host/a?id=5"),
          ("https://host/a#$name=secret&x=1", "https://host/a#x=1"),
          ("https://host/a#/b?$name=secret", "https://host/a#/b"),
          ("https://host/a?id=5#b?$name=secret", "https://host/a?id=5#b"),
        ]) {
          expect(_written(address), kept, reason: address);
        }
      }
      expect(
        _written("https://host/a?keys=1;monkey=2&author=3#design"),
        "https://host/a?keys=1;monkey=2&author=3#design",
      );
    });

    test("t, s and p stay without a user beside them", () {
      for (final address in [
        "https://host/?p=101",
        "https://host/?p=102",
        "https://host/a?t=90&s=tag",
      ]) {
        expect(_written(address), address);
      }
      expect(
        _written("https://host/a?p=secret&u=me&id=5"),
        "https://host/a?id=5",
      );
    });

    test("in a password that is not escaped", () {
      for (final password in ["se/cret", "se#cret", "se?cret", "/x", "s@e"]) {
        expect(
          _written("https://me:$password@host/a@b.mp3"),
          "https://host/a@b.mp3",
          reason: password,
        );
      }
      for (final address in [
        "https://host:8000/a@b.mp3",
        "https://host/@user/a.mp3",
        "https://[::1]:8000/a@b.mp3",
      ]) {
        expect(_written(address), address);
      }
    });

    test("in an address after spaces", () {
      expect(_written("  https://u:p@host/a?token=x"), "https://host/a");
    });

    test("in an address inside another", () {
      expect(
        _written("https://proxy/https://u:p@host/a?token=x&id=5"),
        "https://proxy/https://host/a?id=5",
      );
      expect(
        _written(
          "https://proxy/?url=${Uri.encodeComponent("https://u:p@host/?key=x")}"
          "&id=5",
        ),
        "https://proxy/?url=${Uri.encodeComponent("https://host/")}&id=5",
      );
    });

    test("in the login or query of a source's location", () {
      for (final location in [
        "amped-source://me:secret@plex-1/42?token=secret#key=secret",
        "amped-source://me@plex-1/42?x=secret",
        "amped-source://plex-1/42#secret",
      ]) {
        expect(_written(location), "amped-source://plex-1/42");
      }
      final email = SourceLocation.build("plex-1", "a@b?c#d");
      expect(_written(email), email);
    });

    test("in an address within a text", () {
      String title(String title) => BookmarkFile.decode(
        _file([_mark("a", title: title)]).encode(),
      )!.bookmarks.single.title;

      expect(
        title("Live: https://u:p@host/a?token=x at 5 (https://b/?key=x&id=1"),
        "Live: https://host/a at 5 (https://b/?id=1",
      );
      expect(title(" https://u:my pass/word@host/a"), " https://host/a");
      expect(title("stream.mp3?token=x"), "stream.mp3");
      for (final kept in [
        "What is the key? A token; p=5",
        "Me @ https://host/ and you@home",
        "a  b\nc",
      ]) {
        expect(title(kept), kept);
      }

      final text = BookmarkFile(
        sources: const {},
        folders: const [
          BookmarkFolder(1, "https://host/?key=secret", BookmarkKind.music),
        ],
        bookmarks: [
          Bookmark(
            location: "a",
            title: "T",
            kind: BookmarkKind.music,
            added: DateTime(2026),
            artist: "https://me:secret@host/",
            note: "see https://host/?sig=secret",
          ),
        ],
      ).encode();
      expect(text, isNot(contains("secret")));
    });

    test("in a source's server or an origin", () {
      const server = "https://me:secret@host/feed?token=secret";
      final text = _file(
        [_mark("amped-source://podcast-2/1", origin: "podcast|$server")],
        sources: {
          "podcast-1": const BookmarkSourceRef(
            type: "podcast",
            server: server,
          ),
        },
      ).encode();
      expect(text, isNot(contains("secret")));
      final file = BookmarkFile.decode(text)!;
      expect(file.sources.values.single.server, "https://host/feed");
      expect(file.bookmarks.single.origin, "podcast|https://host/feed");
    });
  });

  test("an origin ignores a trailing slash, the host's case and a login", () {
    String origin(String server) =>
        BookmarkSourceRef(type: "plex", server: server).origin;

    expect(
      origin("https://Music.Example.com/Sub/"),
      "plex|https://music.example.com/Sub",
    );
    for (final same in [
      "https://music.example.com/Sub",
      " HTTPS://music.example.com:443/Sub// ",
      "https://me:pw@music.example.com/Sub?token=x",
    ]) {
      expect(origin(same), "plex|https://music.example.com/Sub", reason: same);
    }
    expect(
      origin("https://music.example.com/sub"),
      isNot(origin("https://music.example.com/Sub")),
    );
    expect(
      origin("https://host/feed/?show=1"),
      origin("https://host/feed?show=1"),
    );
    expect(
      origin("https://host/feed?show=2"),
      isNot(origin("https://host/feed?show=1")),
    );
  });

  test("a time added that can't be is read as now", () {
    DateTime added(String text) => BookmarkFile.decode(
      jsonEncode({
        "amped_bookmarks": 1,
        "bookmarks": [
          {"location": "a", "kind": "music", "added": text},
        ],
      }),
    )!.bookmarks.single.added;

    final before = DateTime.now();
    for (final text in [
      "-200000-01-01T00:00:00Z",
      "0001-01-01T00:00:00Z",
      "1969-12-31T23:59:59Z",
      "9999-01-01T00:00:00Z",
      "+275760-09-13T00:00:00Z",
      "+999999-01-01T00:00:00Z",
    ]) {
      final read = added(text);
      expect(read.isBefore(before), isFalse, reason: text);
      expect(read.isAfter(DateTime.now()), isFalse, reason: text);
    }
    expect(added("1970-01-01T00:00:00Z").toUtc(), DateTime.utc(1970));
  });

  test("garbage, a truncated file and version 2 decode to null", () {
    final good = _file([_mark("a")]).encode();
    expect(BookmarkFile.decode(good), isNotNull);
    for (final bad in [
      "",
      "garbage",
      "[]",
      "null",
      "{}",
      good.substring(0, good.length - 5),
      '{"amped_bookmarks": 2, "sources": {}, "folders": [], "bookmarks": []}',
      '{"amped_bookmarks": 1}',
      '{"amped_bookmarks": 1, "bookmarks": {}}',
    ]) {
      expect(BookmarkFile.decode(bad), isNull, reason: bad);
    }
  });

  test("an entry without a location is skipped, the rest are read", () {
    final file = BookmarkFile.decode(
      jsonEncode({
        "amped_bookmarks": 1,
        "sources": {"a": 5, "b": <String, Object?>{}},
        "folders": [
          3,
          {"id": 1, "name": "No kind"},
        ],
        "bookmarks": [
          {"title": "No location", "kind": "music"},
          {"location": "", "title": "Empty", "kind": "music"},
          {"location": 5, "title": "Number", "kind": "music"},
          {"location": "amped-source://plex-1/%FF", "kind": "music"},
          {"location": "amped-source://plex-1", "kind": "music"},
          "text",
          {"location": "unknown", "title": "Newer", "kind": "smell"},
          {"location": "bare", "kind": "music"},
          {
            "location": "odd",
            "title": 1,
            "kind": "music",
            "artist": 2,
            "duration_ms": "x",
            "position_ms": -5,
            "note": 3,
            "folder": "y",
            "added": "yesterday",
            "origin": 4,
          },
          {
            "location": "good",
            "title": "Good",
            "kind": "radio",
            "added": "2026-01-02T03:04:05Z",
          },
        ],
      }),
    )!;
    expect(file.sources, isEmpty);
    expect(file.folders, isEmpty);
    expect(file.bookmarks.map((b) => (b.location, b.title)), [
      ("bare", "bare"),
      ("odd", "odd"),
      ("good", "Good"),
    ]);
    expect(file.bookmarks[1].position, isNull);
    expect(
      file.bookmarks.last.added.toUtc(),
      DateTime.utc(2026, 1, 2, 3, 4, 5),
    );
  });
}
