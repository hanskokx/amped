import "dart:convert";
import "dart:io";

import "package:amped_audiobookshelf/amped_audiobookshelf.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:test/test.dart";

void main() {
  late HttpServer http;
  String address() => "http://127.0.0.1:${http.port}";

  /// The bodies of the progress updates the fake received.
  late List<Map<String, dynamic>> patches;

  test("the user a token signs in as is known", () async {
    final client = AudiobookshelfClient(server: address(), token: "abs-token");
    addTearDown(client.close);
    expect(await client.userName(), "sam");
  });

  setUp(() async {
    patches = [];
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) {
      final response = request.response;
      final path = request.uri.path;
      final authorized =
          request.headers.value("Authorization") == "Bearer abs-token";
      if (path.startsWith("/api/") && !authorized) {
        response
          ..statusCode = HttpStatus.unauthorized
          ..close();
      } else if (path == "/api/libraries") {
        response
          ..write(
            jsonEncode({
              "libraries": [
                {"id": "b", "mediaType": "book"},
                {"id": "p", "mediaType": "podcast"},
              ],
            }),
          )
          ..close();
      } else if (path == "/api/libraries/p/items") {
        response
          ..write(
            jsonEncode({
              "results": [
                {"id": "item1"},
              ],
            }),
          )
          ..close();
      } else if (request.method == "PATCH" &&
          path == "/api/me/progress/item1/ep1") {
        utf8.decoder.bind(request).join().then((body) {
          patches.add(jsonDecode(body) as Map<String, dynamic>);
          response.close();
        });
      } else if (path == "/api/me") {
        response
          ..write(
            jsonEncode({
              "username": "sam",
              "mediaProgress": [
                {
                  "libraryItemId": "item1",
                  "episodeId": "ep1",
                  "progress": 0.25,
                  "isFinished": false,
                },
              ],
            }),
          )
          ..close();
      } else if (path == "/api/me/progress/item1/ep1") {
        response
          ..write(
            jsonEncode({
              "currentTime": 754.5,
              "progress": 0.25,
              "isFinished": false,
            }),
          )
          ..close();
      } else if (path == "/api/items/item1") {
        response
          ..write(
            jsonEncode({
              "id": "item1",
              "media": {
                "metadata": {
                  "title": "ABS Show",
                  "author": "Narrator",
                  "description": "<p>The <i>show</i>.</p>",
                },
                "episodes": [
                  {
                    "id": "ep1",
                    "title": "Ep",
                    "description": "About &quot;Ep&quot;<br>Line two",
                    "episode": "4",
                    "publishedAt": 1672574400000,
                    "audioFile": {"ino": "99", "duration": 12.5},
                  },
                ],
              },
            }),
          )
          ..close();
      } else {
        response
          ..statusCode = HttpStatus.notFound
          ..close();
      }
    });
  });

  tearDown(() => http.close(force: true));

  test("Audiobookshelf lists the episodes of podcast libraries", () async {
    final client = AudiobookshelfClient(
      server: address(),
      token: "abs-token",
    );
    await client.ping();
    final pages = <List<TrackTags>>[];
    await client.podcasts(onPage: pages.add, pathOf: (id) => "loc:$id");
    expect(pages.single, hasLength(1));
    final track = pages.single.single;
    expect(track.path, "loc:item1|99");
    expect(track.album, "ABS Show");
    expect(track.trackNumber, 4);
    expect(track.published, DateTime.utc(2023, 1, 1, 12));
    expect(track.progress, 0.25);
    expect(track.description, 'About "Ep"\nLine two');
    expect(track.showDescription, "The show.");
    expect(
      await client.resumePosition("item1|99"),
      const Duration(seconds: 754, milliseconds: 500),
    );
    expect(await client.resumePosition("item1|unknown"), isNull);
    expect(track.duration, const Duration(milliseconds: 12500));
    expect(track.imageUrl, contains("/api/items/item1/cover"));
    expect(client.streamUrl("item1|99"), contains("/api/items/item1/file/99"));
    client.close();
    final bad = AudiobookshelfClient(server: address(), token: "no");
    await expectLater(bad.ping(), throwsA(isA<RemoteAuthException>()));
    bad.close();
  });

  test("the client tells Audiobookshelf how far the user got", () async {
    final client = AudiobookshelfClient(
      server: address(),
      token: "abs-token",
    );
    await client.reportProgress(
      "item1|99",
      const Duration(seconds: 30),
      const Duration(seconds: 120),
      finished: false,
    );
    await client.reportProgress(
      "item1|99",
      const Duration(seconds: 120),
      const Duration(seconds: 120),
      finished: true,
    );
    client.close();
    expect(patches, hasLength(2));
    expect(patches.first["currentTime"], 30);
    expect(patches.first["duration"], 120);
    expect(patches.first["progress"], 0.25);
    expect(patches.first["isFinished"], isFalse);
    expect(patches.last["isFinished"], isTrue);
    expect(patches.last["progress"], 1);
  });

  group("addresses and ids", () {
    test("a server's address gets a scheme and loses trailing slashes", () {
      expect(
        AudiobookshelfClient.normalizeServer("  books.example.com// "),
        "http://books.example.com",
      );
      expect(
        AudiobookshelfClient.normalizeServer("https://books.example.com/"),
        "https://books.example.com",
      );
    });

    test("an audio file is named by its item and ino", () {
      expect(
        AudiobookshelfClient.fileId("item", {"ino": "7"}),
        "item|7",
      );
    });

    test("a file only the video engine plays keeps its extension", () {
      final id = AudiobookshelfClient.fileId("item", {
        "ino": "7",
        "metadata": {"ext": ".M4B"},
      });

      expect(id, "item|7.m4b");
      expect(AudiobookshelfClient.inoOf(id), "7");
    });

    test("an id that is not an item and a file has no ino", () {
      expect(AudiobookshelfClient.inoOf("item"), "");
      expect(AudiobookshelfClient.inoOf("a|b|c"), "");
    });

    test("a stream address needs an item and a file", () {
      final client = AudiobookshelfClient(server: "http://s", token: "t");
      addTearDown(client.close);

      expect(client.streamUrl("item|7"), contains("/api/items/item/file/7"));
      expect(client.streamUrl("item|7"), contains("token=t"));
      expect(() => client.streamUrl("item"), throwsA(isA<PodcastException>()));
    });
  });

  test("a refused token says what the server said", () async {
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => other.close(force: true));
    other.listen(
      (request) => request.response
        ..statusCode = HttpStatus.unauthorized
        ..write("Unauthorized")
        ..close(),
    );
    final client = AudiobookshelfClient(
      server: "http://127.0.0.1:${other.port}",
      token: "x",
    );
    addTearDown(client.close);

    await expectLater(
      client.ping(),
      throwsA(
        isA<RemoteAuthException>().having(
          (e) => e.message,
          "message",
          "Unauthorized",
        ),
      ),
    );
  });

  group("subscribing a podcast", () {
    /// A fake server with [podcastFolders]; records what it was told to
    /// subscribe.
    Future<({HttpServer server, List<Map<String, dynamic>> posts})> fake({
      required List<Map<String, dynamic>> podcastFolders,
      List<String>? checked,
    }) async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final posts = <Map<String, dynamic>>[];
      server.listen((request) {
        final response = request.response;
        if (request.uri.path == "/api/libraries") {
          response
            ..write(
              jsonEncode({
                "libraries": [
                  {
                    "id": "b",
                    "mediaType": "book",
                    "folders": [
                      {"id": "bf", "fullPath": "/books"},
                    ],
                  },
                  {
                    "id": "p",
                    "mediaType": "podcast",
                    "folders": podcastFolders,
                  },
                ],
              }),
            )
            ..close();
        } else if (request.method == "POST" &&
            request.uri.path == "/api/podcasts") {
          utf8.decoder.bind(request).join().then((body) {
            posts.add(jsonDecode(body) as Map<String, dynamic>);
            response
              ..write(jsonEncode({"id": "new-item"}))
              ..close();
          });
        } else if (request.uri.path.endsWith("/checknew")) {
          checked?.add("${request.uri.path}?${request.uri.query}");
          response.close();
        } else {
          response
            ..statusCode = HttpStatus.notFound
            ..close();
        }
      });
      return (server: server, posts: posts);
    }

    test("it lands in the first folder of the first podcast library", () async {
      final captured = await fake(
        podcastFolders: [
          {"id": "pf", "fullPath": "/podcasts"},
        ],
      );
      addTearDown(() => captured.server.close(force: true));
      final client = AudiobookshelfClient(
        server: "http://127.0.0.1:${captured.server.port}",
        token: "abs-token",
      );
      addTearDown(client.close);

      await client.subscribePodcast("My: Show", "https://example.com/a.xml");

      expect(captured.posts, hasLength(1));
      final post = captured.posts.single;
      expect(post["libraryId"], "p");
      expect(post["folderId"], "pf");
      expect(post["path"], "/podcasts/My Show");
      final media = post["media"] as Map<String, dynamic>;
      expect(media["autoDownloadEpisodes"], isTrue);
      final metadata = media["metadata"] as Map<String, dynamic>;
      expect(metadata["feedUrl"], "https://example.com/a.xml");
      expect(metadata["title"], "My: Show");
    });

    test("the server is asked to fetch the latest episodes", () async {
      final checked = <String>[];
      final captured = await fake(
        checked: checked,
        podcastFolders: [
          {"id": "pf", "fullPath": "/podcasts"},
        ],
      );
      addTearDown(() => captured.server.close(force: true));
      final client = AudiobookshelfClient(
        server: "http://127.0.0.1:${captured.server.port}",
        token: "abs-token",
      );
      addTearDown(client.close);

      await client.subscribePodcast("Show", "https://example.com/a.xml");

      expect(checked, ["/api/podcasts/new-item/checknew?limit=3"]);
    });

    Future<({HttpServer server, List<String> checked})> feeds() async {
      final checked = <String>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) {
        final response = request.response;
        final path = request.uri.path;
        if (path.endsWith("/checknew")) {
          checked.add("$path?${request.uri.query}");
          if (path.contains("/refused/")) {
            response.statusCode = HttpStatus.forbidden;
          }
        } else if (path == "/api/libraries") {
          response.write(
            jsonEncode({
              "libraries": [
                {"id": "b", "mediaType": "book"},
                {"id": "p", "mediaType": "podcast"},
              ],
            }),
          );
        } else if (path == "/api/libraries/p/items") {
          response.write(
            jsonEncode({
              "results": [
                {"id": "refused"},
                {"id": "news"},
              ],
            }),
          );
        } else {
          response.statusCode = HttpStatus.notFound;
        }
        response.close();
      });
      addTearDown(() => server.close(force: true));
      return (server: server, checked: checked);
    }

    AudiobookshelfClient clientOf(HttpServer server) {
      final client = AudiobookshelfClient(
        server: "http://127.0.0.1:${server.port}",
        token: "abs-token",
      );
      addTearDown(client.close);
      return client;
    }

    test("every podcast's feed is checked, past one that is refused", () async {
      final fake = await feeds();

      await clientOf(fake.server).checkForNewEpisodes();

      expect(fake.checked, [
        "/api/podcasts/refused/checknew?limit=3",
        "/api/podcasts/news/checknew?limit=3",
      ]);
    });

    test("only the named podcasts' feeds are checked", () async {
      final fake = await feeds();

      await clientOf(fake.server).checkForNewEpisodes(itemIds: {"news"});

      expect(fake.checked, ["/api/podcasts/news/checknew?limit=3"]);
    });

    test("a server with no podcast library cannot be subscribed to", () async {
      final captured = await fake(podcastFolders: <Map<String, dynamic>>[]);
      addTearDown(() => captured.server.close(force: true));
      final client = AudiobookshelfClient(
        server: "http://127.0.0.1:${captured.server.port}",
        token: "abs-token",
      );
      addTearDown(client.close);

      await expectLater(
        client.subscribePodcast("Show", "https://example.com/a.xml"),
        throwsA(
          isA<PodcastException>().having(
            (e) => e.failure.problem,
            "problem",
            SourceProblem.noPodcastLibrary,
          ),
        ),
      );
      expect(captured.posts, isEmpty);
    });
  });
}
