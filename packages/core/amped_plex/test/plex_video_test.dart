import "dart:convert";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_plex/amped_plex.dart";
import "package:test/test.dart";

Map<String, dynamic> _part(String key) => {
  "Media": [
    {
      "bitrate": 800,
      "audioChannels": 6,
      "duration": 5000,
      "Part": [
        {"key": key},
      ],
    },
  ],
};

void main() {
  late HttpServer http;
  late List<Uri> requests;
  late List<String> methods;

  setUp(() async {
    requests = [];
    methods = [];
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      requests.add(request.uri);
      methods.add(request.method);
      final query = request.uri.queryParameters;
      Object container = {};
      switch (request.uri.path) {
        case "/library/sections":
          container = {
            "Directory": [
              {"key": "1", "type": "movie"},
              {"key": "3", "type": "show"},
              {"key": "2", "type": "artist"},
            ],
          };
        case "/library/sections/1/all":
          container = {
            "Metadata": [
              {
                "ratingKey": "m1",
                "title": "A Movie",
                "summary": " Plot. ",
                "year": "1999",
                "duration": 1000,
                "viewOffset": 250,
                "originallyAvailableAt": "1999-03-31",
                "addedAt": 1600000000,
                "lastViewedAt": 1700000000,
                "thumb": "/thumb/m1",
                "userRating": 7.0,
                ..._part("/library/parts/m1/file.mkv"),
              },
              {"title": "no file"},
            ],
          };
        case "/library/sections/3/all":
          container = query["type"] == "2"
              ? {
                  "Metadata": [
                    {"ratingKey": "s1", "summary": "About the show."},
                    {"ratingKey": "s2", "summary": ""},
                  ],
                }
              : {
                  "Metadata": [
                    {
                      "ratingKey": "e1",
                      "title": "Pilot",
                      "grandparentTitle": "The Show",
                      "grandparentRatingKey": "s1",
                      "grandparentThumb": "/thumb/show",
                      "parentTitle": "Season 1",
                      "parentThumb": "/thumb/season",
                      "duration": 1000,
                      "viewCount": 2,
                      ..._part("/library/parts/e1/file.mp4"),
                    },
                  ],
                };
        case "/playlists":
          container = {
            "Metadata": [
              {"ratingKey": 9, "title": "Weekend"},
              {"title": "no key"},
              {"ratingKey": 10, "title": 5},
            ],
          };
        case "/playlists/9/items":
          container = {
            "Metadata": [
              {"title": "x", ..._part("/library/parts/p1/f.mkv")},
              {"title": "nofile"},
            ],
          };
        case "/:/rate":
          break;
        default:
          request.response.statusCode = 404;
      }
      if (request.uri.path != "/:/rate" && request.response.statusCode == 200) {
        request.response.write(jsonEncode({"MediaContainer": container}));
      }
      await request.response.close();
    });
  });
  tearDown(() => http.close(force: true));

  PlexClient client() =>
      PlexClient(server: "127.0.0.1:${http.port}/", token: "t");

  test(
    "movies and episodes carry their dates, progress and pictures",
    () async {
      final videos = <TrackTags>[];
      await client().videos(onPage: videos.addAll, pathOf: (key) => "v:$key");
      expect(videos.map((v) => v.path), [
        "v:/library/parts/m1/file.mkv",
        "v:/library/parts/e1/file.mp4",
      ]);
      final movie = videos.first;
      expect(movie.title, "A Movie");
      expect(movie.description, "Plot.");
      expect(movie.year, 1999);
      expect(movie.progress, 0.25);
      expect(movie.published, DateTime.parse("1999-03-31"));
      expect(
        movie.added,
        DateTime.fromMillisecondsSinceEpoch(1600000000000, isUtc: true),
      );
      expect(
        movie.lastWatched,
        DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true),
      );
      expect(movie.imageUrl, contains("/thumb/m1"));
      expect(movie.imageUrl, contains("X-Plex-Token=t"));
      expect(movie.rating, 4);
      expect(movie.ratingId, "m1");
      expect(movie.artist, isNull);
      expect(movie.bitrate, 800);
      expect(movie.channels, 6);
      final episode = videos.last;
      expect(episode.artist, "The Show");
      expect(episode.album, "Season 1");
      expect(episode.progress, 1.0);
      expect(episode.showDescription, "About the show.");
      expect(episode.showImageUrl, contains("/thumb/show"));
      expect(episode.seasonImageUrl, contains("/thumb/season"));
      expect(episode.duration, const Duration(seconds: 1));
    },
  );

  test("a cancelled video load asks for no items", () async {
    final videos = <TrackTags>[];
    await client().videos(onPage: videos.addAll, isCancelled: () => true);
    expect(videos, isEmpty);
    expect(requests.where((u) => u.path.endsWith("/all")), isEmpty);
    await client().tracks(onPage: videos.addAll, isCancelled: () => true);
    expect(videos, isEmpty);
  });

  test("video playlists list their items' paths by name", () async {
    final lists = await client().videoPlaylists();
    expect(lists.keys, ["Weekend"]);
    expect(lists["Weekend"], hasLength(1));
    expect(lists["Weekend"]!.single, contains("/library/parts/p1/f.mkv"));
    final named = await client().videoPlaylists(pathOf: (key) => "p:$key");
    expect(named["Weekend"], ["p:/library/parts/p1/f.mkv"]);
  });

  test("ratings are sent as twice the stars, or -1 to remove", () async {
    await client().setRating("m1", 3);
    await client().setRating("m1", 0);
    final rates = requests.where((u) => u.path == "/:/rate").toList();
    expect(rates.map((u) => u.queryParameters["rating"]), ["6", "-1"]);
    expect(rates.first.queryParameters["key"], "m1");
    expect(methods.where((m) => m == "PUT"), hasLength(2));
  });

  test("the remote names items by source and needs a rating key", () async {
    final remote = PlexRemote(
      SourceConnection(
        id: "px",
        server: "http://127.0.0.1:${http.port}",
        user: "u",
      ),
      "t",
    );
    await remote.check();
    final videos = <TrackTags>[];
    await remote.loadVideos(videos.addAll, () => false);
    expect(
      videos.first.path,
      SourceLocation.build("px", "/library/parts/m1/file.mkv"),
    );
    final lists = await remote.loadVideoPlaylists();
    expect(lists["Weekend"]!.single, startsWith("amped-source://px/"));
    await remote.setRating("part", 4, ratingId: "m1");
    expect(requests.last.queryParameters["key"], "m1");
    expect(
      () => remote.setRating("part", 4),
      throwsA(isA<PlexException>()),
    );
    expect(remote.coverUrl("x"), isNull);
    expect(remote.streamUrl("/library/parts/1"), contains("X-Plex-Token=t"));
    await remote.load((_) {}, () => true);
    remote.close();
  });

  test("a body that is JSON but no media container is reported", () async {
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => other.close(force: true));
    other.listen(
      (r) => r.response
        ..write("[1]")
        ..close(),
    );
    await expectLater(
      PlexClient(server: "127.0.0.1:${other.port}", token: "t").ping(),
      throwsA(isA<PlexException>()),
    );
  });

  test("an unreachable server is reported", () async {
    final port = http.port;
    await http.close(force: true);
    await expectLater(
      PlexClient(server: "127.0.0.1:$port", token: "t").ping(),
      throwsA(isA<PlexException>()),
    );
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  });
}
