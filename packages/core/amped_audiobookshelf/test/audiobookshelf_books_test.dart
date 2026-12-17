import "dart:convert";
import "dart:io";

import "package:amped_audiobookshelf/amped_audiobookshelf.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:test/test.dart";

Map<String, dynamic> _book() => {
  "id": "book1",
  "mediaType": "book",
  "media": {
    "metadata": {
      "title": "The Book",
      "authorName": "An Author",
      "narratorName": "A Narrator",
      "description": "<p>About it.</p>",
      "publishedYear": "2001",
      "genres": ["Fantasy", 3],
      "series": [
        {"name": "The Saga"},
      ],
    },
    "audioFiles": [
      {
        "ino": "f2",
        "index": 2,
        "duration": 100,
        "metaTags": {"tagTitle": "Second"},
        "metadata": {"ext": ".m4b"},
      },
      {
        "ino": "f1",
        "index": 1,
        "duration": 200,
        "metaTags": {"tagTitle": " "},
      },
      {"index": 3, "duration": 5},
    ],
    "chapters": [
      {"start": 0, "title": "Start"},
      {"start": 250, "title": "Middle"},
      {"start": 4000, "title": "Late"},
      {"start": 99999, "title": "Beyond"},
      {"start": 150},
    ],
  },
};

void main() {
  late HttpServer http;
  late List<Map<String, dynamic>> patches;
  late Map<String, dynamic> progress;
  var meStatus = 200;

  String address() => "http://127.0.0.1:${http.port}";

  setUp(() async {
    patches = [];
    meStatus = 200;
    progress = {"currentTime": 250, "isFinished": false};
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      final response = request.response;
      final path = request.uri.path;
      Object? body;
      var status = 200;
      if (path == "/api/libraries") {
        body = {
          "libraries": [
            {"id": "b", "mediaType": "book"},
            "odd",
            {"id": "p", "mediaType": "podcast"},
          ],
        };
      } else if (path == "/api/libraries/b/items") {
        body = {
          "results": [
            {"id": "book1"},
            "odd",
            {"id": "empty"},
          ],
        };
      } else if (path == "/api/libraries/p/items") {
        body = {
          "results": [
            {"id": "pod"},
          ],
        };
      } else if (path == "/api/me") {
        status = meStatus;
        body = {
          "mediaProgress": [
            {"libraryItemId": "book1", "currentTime": 250, "isFinished": false},
            {"libraryItemId": 5},
            "odd",
          ],
        };
      } else if (path == "/api/items/book1") {
        body = _book();
      } else if (path == "/api/items/empty") {
        body = {"id": "empty", "media": {}};
      } else if (path == "/api/items/pod") {
        body = {
          "id": "pod",
          "media": {
            "metadata": {"title": "Pod"},
            "episodes": [
              {
                "id": "e1",
                "title": "One",
                "duration": 30,
                "publishedAt": 1672574400000,
                "audioFile": {"ino": "i1"},
              },
              {
                "id": "e2",
                "title": "Two",
                "publishedAt": 1672660800000,
                "audioFile": {"ino": "i2", "duration": 61.5},
              },
              {"id": "e3", "audioFile": {}},
            ],
          },
        };
      } else if (path == "/api/me/progress/book1") {
        if (request.method == "PATCH") {
          patches.add(
            jsonDecode(await utf8.decoder.bind(request).join())
                as Map<String, dynamic>,
          );
        } else {
          body = progress;
        }
      } else if (path == "/api/me/progress/pod/e1") {
        status = 404;
      } else {
        status = 404;
      }
      response.statusCode = status;
      if (body != null) response.write(jsonEncode(body));
      await response.close();
    });
  });
  tearDown(() => http.close(force: true));

  AudiobookshelfClient client() =>
      AudiobookshelfClient(server: address(), token: "t");

  test("a book's audio files become numbered tracks of one album", () async {
    final pages = <List<TrackTags>>[];
    await client().books(onPage: pages.add, pathOf: (id) => "loc:$id");
    final tracks = pages.single;
    expect(tracks.map((t) => t.path), ["loc:book1|f1", "loc:book1|f2.m4b"]);
    final first = tracks.first;
    expect(first.album, "The Book");
    expect(first.artist, "An Author");
    expect(first.title, "Part 1");
    expect(tracks.last.title, "Second");
    expect(first.trackNumber, 1);
    expect(first.year, 2001);
    expect(first.series, "The Saga");
    expect(first.genres, ["Audiobook", "Fantasy"]);
    expect(first.duration, const Duration(seconds: 200));
    expect(first.showDescription, "Narrated by A Narrator\n\nAbout it.");
    // The user is 250 seconds in: all of the first file, a quarter of the
    // second after its 200-second start.
    expect(first.progress, 1.0);
    expect(tracks.last.progress, 0.5);
    expect(first.description, contains("0:00  Start"));
    expect(first.description, isNot(contains("Middle")));
    expect(tracks.last.description, contains("0:50  Middle"));
    expect(tracks.last.description, contains("Chapter"));
  });

  test("a single-file book is titled after the book", () {
    final item = _book();
    (item["media"] as Map)["audioFiles"] = [
      {"ino": "only", "duration": 10},
    ];
    ((item["media"] as Map)["metadata"] as Map)
      ..remove("authorName")
      ..remove("series")
      ..["seriesName"] = "Other Saga #3"
      ..["authors"] = [
        {"name": "A"},
        {"name": "B"},
      ];
    final plain = jsonDecode(jsonEncode(item)) as Map<String, dynamic>;
    final tracks = client().bookTracks(plain, (id) => id, {
      "book1": (current: 0.0, finished: false),
    });
    expect(tracks.single.title, "The Book");
    expect(tracks.single.artist, "A, B");
    expect(tracks.single.series, "Other Saga");
    expect(tracks.single.progress, 0.0);
    expect(
      client().bookTracks({
        "id": "x",
        "media": <String, dynamic>{},
      }, (id) => id),
      isEmpty,
    );
    final done = client().bookTracks(plain, (id) => id, {
      "book1": (current: 1.0, finished: true),
    });
    expect(done.single.progress, 1.0);
  });

  test("a cancelled load of books stops", () async {
    final pages = <List<TrackTags>>[];
    await client().books(
      onPage: pages.add,
      pathOf: (id) => id,
      isCancelled: () => true,
    );
    expect(pages, isEmpty);
  });

  test("a podcast's episodes are numbered by their dates", () async {
    final tracks = client().podcastTracks(
      await _fetch(address(), "/api/items/pod"),
      (id) => id,
    );
    expect(tracks, hasLength(2));
    expect(tracks.map((t) => t.trackNumber), [1, 2]);
    expect(tracks.last.duration, const Duration(milliseconds: 61500));
    expect(tracks.first.duration, const Duration(seconds: 30));
  });

  test("resuming a book finds the position inside its file", () async {
    final c = client();
    // 250 s into the book is 50 s into the second file (200 s + 50 s).
    expect(await c.resumePosition("book1|f2"), const Duration(seconds: 50));
    // It is in the second file, not the first.
    expect(await c.resumePosition("book1|f1"), isNull);
    expect(await c.resumePosition("book1|nope"), isNull);
    progress = {"currentTime": 250, "isFinished": true};
    expect(await c.resumePosition("book1|f2"), isNull);
    progress = {"currentTime": 0};
    expect(await c.resumePosition("book1|f2"), isNull);
    progress = {"isFinished": false};
    expect(await c.resumePosition("book1|f2"), isNull);
  });

  test(
    "resuming an episode the server has no progress for starts over",
    () async {
      final c = client();
      expect(await c.resumePosition("pod|i1"), isNull);
      expect(await c.resumePosition("pod|unknown"), isNull);
    },
  );

  test(
    "progress in a book is told as the position in the whole book",
    () async {
      final c = client();
      await c.reportProgress(
        "book1|f2",
        const Duration(seconds: 25),
        const Duration(seconds: 100),
        finished: false,
      );
      await c.reportProgress(
        "book1|f2",
        const Duration(seconds: 100),
        const Duration(seconds: 100),
        finished: true,
      );
      await c.reportProgress(
        "book1|f1",
        const Duration(seconds: 200),
        const Duration(seconds: 200),
        finished: true,
      );
      await c.reportProgress(
        "book1|ghost",
        Duration.zero,
        Duration.zero,
        finished: false,
      );
      expect(patches, hasLength(3));
      expect(patches[0]["currentTime"], 225);
      expect(patches[0]["duration"], 300);
      expect(patches[0]["isFinished"], isFalse);
      expect(patches[1]["isFinished"], isTrue);
      expect(patches[1]["progress"], 1);
      // The first file finishing is not the book finishing.
      expect(patches[2]["isFinished"], isFalse);
      expect(patches[2]["currentTime"], 200);
    },
  );

  test("an unknown episode reports nothing", () async {
    await client().reportProgress(
      "pod|zzz",
      Duration.zero,
      Duration.zero,
      finished: false,
    );
    expect(patches, isEmpty);
  });

  test("a stream URL needs an item and a file", () {
    expect(
      () => client().streamUrl("nofile"),
      throwsA(isA<SourceException>()),
    );
    expect(client().coverUrl("x"), contains("token=t"));
  });

  test("a missing progress list does not stop a listing", () async {
    meStatus = 500;
    final pages = <List<TrackTags>>[];
    await client().books(onPage: pages.add, pathOf: (id) => id);
    expect(pages.single.first.progress, isNull);
  });

  test("the remote hands the work to the client", () async {
    final remote = AudiobookshelfRemote(
      SourceConnection(id: "abs", server: address(), user: "u"),
      "t",
    );
    await remote.check();
    final books = <TrackTags>[];
    await remote.loadBooks(books.addAll, () => false);
    expect(books.first.path, SourceLocation.build("abs", "book1|f1"));
    final podcasts = <TrackTags>[];
    await remote.load(podcasts.addAll, () => false);
    await remote.loadVideos((_) => fail("no videos"), () => false);
    expect(
      await remote.resumePosition("book1|f2"),
      const Duration(seconds: 50),
    );
    await remote.reportProgress(
      "book1|f2",
      const Duration(seconds: 10),
      const Duration(seconds: 100),
      finished: false,
    );
    expect(patches, hasLength(1));
    expect(remote.coverUrl("book1|f1"), contains("/api/items/book1/cover"));
    expect(remote.streamUrl("book1|f1"), contains("/file/f1"));
    remote.close();
  });
}

Future<Map<String, dynamic>> _fetch(String address, String path) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(
      Uri.parse("$address$path"),
    )).close();
    return jsonDecode(await response.transform(utf8.decoder).join())
        as Map<String, dynamic>;
  } finally {
    client.close(force: true);
  }
}
