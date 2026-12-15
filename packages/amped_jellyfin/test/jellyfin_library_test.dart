import "dart:convert";
import "dart:io";

import "package:amped_jellyfin/amped_jellyfin.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:test/test.dart";

class _Call {
  _Call(this.method, this.uri, this.body);

  final String method;
  final Uri uri;
  final String body;
}

void main() {
  late HttpServer http;
  late List<_Call> calls;

  /// What the fake returns for `/Users/u1/Items`, by item type.
  late Map<String, Object> items;

  setUp(() async {
    calls = [];
    items = {};
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      final body = await utf8.decoder.bind(request).join();
      calls.add(_Call(request.method, request.uri, body));
      Object reply = {};
      var status = 200;
      final path = request.uri.path;
      if (path == "/Users/AuthenticateByName") {
        reply = {
          "AccessToken": "tok",
          "User": {"Id": "u1"},
        };
      } else if (path == "/Users/u1/Items") {
        reply = {
          "Items": items[request.uri.queryParameters["IncludeItemTypes"]] ?? [],
        };
      } else if (path == "/Playlists/pl1/Items") {
        reply = {
          "Items": [
            {
              "Id": "v1",
              "MediaSources": [
                {"Path": "/v/one.mkv"},
              ],
            },
            {"Id": "nofile"},
            {"noid": true},
          ],
        };
      } else if (path.startsWith("/UserItems/")) {
        status = 204;
      } else {
        status = 404;
      }
      request.response.statusCode = status;
      if (status != 204) request.response.write(jsonEncode(reply));
      await request.response.close();
    });
  });
  tearDown(() => http.close(force: true));

  JellyfinClient client() => JellyfinClient(
    server: "http://127.0.0.1:${http.port}/",
    user: "hans",
    password: "pw",
  );

  test("episodes are listed under their show and season", () async {
    items["Series"] = [
      {"Id": "show1", "Overview": " A show. "},
      {"Id": "show2", "Overview": "  "},
    ];
    items["Movie,Episode"] = [
      {
        "Id": "ep1",
        "Name": "Pilot",
        "SeriesName": "The Show",
        "SeriesId": "show1",
        "SeasonId": "season1",
        "SeasonName": "Season 1",
        "SeriesPrimaryImageTag": "st",
        "ParentPrimaryImageTag": "pt",
        "ImageTags": {"Primary": "it"},
        "IndexNumber": 1,
        "ProductionYear": "2020",
        "PremiereDate": "2020-01-02T00:00:00Z",
        "DateCreated": "2021-01-02T00:00:00Z",
        "RunTimeTicks": 100 * 10000000,
        "MediaSources": [
          {
            "Path": "/tv/pilot.MP4",
            "MediaStreams": [
              {"Type": "Video"},
              {"Type": "Audio", "Channels": "6"},
            ],
          },
        ],
        "UserData": {
          "Played": false,
          "PlaybackPositionTicks": 25 * 10000000,
          "LastPlayedDate": "2022-03-04T00:00:00Z",
        },
      },
      {
        "Id": "ep2",
        "Name": "Seen",
        "UserData": {"Played": true},
        "MediaSources": [
          {"Path": "/tv/seen"},
        ],
      },
      {"Name": "no id"},
    ];
    final videos = <TrackTags>[];
    await client().videos(onPage: videos.addAll, pathOf: (id) => "v:$id");
    expect(videos.map((v) => v.path), ["v:ep1.mp4", "v:ep2"]);
    final pilot = videos.first;
    expect(pilot.artist, "The Show");
    expect(pilot.album, "Season 1");
    expect(pilot.showDescription, "A show.");
    expect(pilot.progress, 0.25);
    expect(pilot.year, 2020);
    expect(pilot.channels, 6);
    expect(pilot.published, DateTime.utc(2020, 1, 2));
    expect(pilot.added, DateTime.utc(2021, 1, 2));
    expect(pilot.lastWatched, DateTime.utc(2022, 3, 4));
    expect(pilot.imageUrl, contains("/Items/ep1/Images/Primary?tag=it"));
    expect(pilot.showImageUrl, contains("/Items/show1/Images/Primary"));
    expect(pilot.seasonImageUrl, contains("/Items/season1/Images/Primary"));
    expect(videos.last.progress, 1.0);
    expect(videos.last.showImageUrl, isNull);
  });

  test("video playlists list the paths of their items by name", () async {
    items["Playlist"] = [
      {"Id": "pl1", "Name": "Weekend", "MediaType": "Video"},
      {"Id": "pl2", "Name": "Songs", "MediaType": "Audio"},
      {"Name": "nameless"},
    ];
    final lists = await client().videoPlaylists(pathOf: (id) => "p:$id");
    expect(lists, {
      "Weekend": ["p:v1.mkv", "p:nofile"],
    });
    expect(await client().videoPlaylists(), isA<Map<String, List<String>>>());
  });

  test("ratings are set as likes of twice the stars, and removed", () async {
    final c = client();
    await c.setRating("item1.flac", 4);
    await c.setRating("item1.flac", 0);
    final rate = calls.firstWhere((c) => c.uri.path.endsWith("UserData"));
    expect(rate.method, "POST");
    expect(rate.uri.path, "/UserItems/item1/UserData");
    expect(jsonDecode(rate.body), {"Rating": 8});
    final clear = calls.firstWhere((c) => c.uri.path.endsWith("/Rating"));
    expect(clear.method, "DELETE");
    expect(clear.uri.queryParameters["userId"], "u1");
  });

  test("loads stop when cancelled and page until a short page", () async {
    items["Audio"] = [
      {
        "Id": "a1",
        "Artists": ["Solo"],
        "Genres": ["x", 1],
      },
    ];
    final first = <TrackTags>[];
    await client().tracks(
      onPage: first.addAll,
      isCancelled: () => calls.any((c) => c.uri.path == "/Users/u1/Items"),
    );
    // Cancelled once the first page was asked for: nothing more is read.
    expect(first.single.artist, "Solo");
    expect(first.single.genres, ["x"]);
    final none = <TrackTags>[];
    await client().tracks(onPage: none.addAll, isCancelled: () => true);
    expect(none, isEmpty);
  });

  test("a track's rating, bitrate and picture come from its fields", () async {
    items["Audio"] = [
      {
        "Id": "a1",
        "Name": "N",
        "RunTimeTicks": 10000.0,
        "ImageTags": {"Primary": "own"},
        "UserData": {"Rating": 8},
        "MediaStreams": [
          {"Type": "Audio", "Channels": 2},
        ],
        "MediaSources": [
          {"Path": "/a/b.c/d", "Bitrate": 128000, "RunTimeTicks": 5},
        ],
      },
    ];
    final tracks = <TrackTags>[];
    await client().tracks(onPage: tracks.addAll);
    expect(tracks.single.rating, 4);
    expect(tracks.single.path, "a1");
    expect(tracks.single.bitrate, 128);
    expect(tracks.single.duration, const Duration(milliseconds: 1));
    expect(tracks.single.imageUrl, contains("tag=own"));
  });

  test("a sign-in without a token is not a Jellyfin server", () async {
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => other.close(force: true));
    other.listen(
      (r) => r.response
        ..write("{}")
        ..close(),
    );
    await expectLater(
      JellyfinClient(
        server: "127.0.0.1:${other.port}",
        user: "u",
        password: "p",
      ).ping(),
      throwsA(isA<JellyfinException>()),
    );
  });

  test(
    "a body that is not an object, or an unreachable server, is reported",
    () async {
      final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      other.listen(
        (r) => r.response
          ..write("[1]")
          ..close(),
      );
      await expectLater(
        JellyfinClient(
          server: "127.0.0.1:${other.port}",
          user: "u",
          password: "p",
        ).ping(),
        throwsA(isA<JellyfinException>()),
      );
      final port = other.port;
      await other.close(force: true);
      await expectLater(
        JellyfinClient(
          server: "127.0.0.1:$port",
          user: "u",
          password: "p",
        ).ping(),
        throwsA(isA<JellyfinException>()),
      );
    },
  );

  test("a refused request with a message and a failed sign-in retry", () async {
    var attempts = 0;
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => other.close(force: true));
    other.listen((r) {
      attempts++;
      r.response
        ..statusCode = 403
        ..write('{"message": "Locked out"}')
        ..close();
    });
    final c = JellyfinClient(
      server: "127.0.0.1:${other.port}",
      user: "u",
      password: "p",
    );
    await expectLater(
      c.ping(),
      throwsA(
        isA<RemoteAuthException>().having((e) => e.message, "m", "Locked out"),
      ),
    );
    await expectLater(c.ping(), throwsA(isA<RemoteAuthException>()));
    expect(attempts, 2);
  });

  test(
    "the remote names items by source and hands work to the client",
    () async {
      items["Audio"] = [
        {
          "Id": "a1",
          "MediaSources": [
            {"Path": "/x.flac"},
          ],
        },
      ];
      items["Playlist"] = [
        {"Id": "pl1", "Name": "L", "MediaType": "Video"},
      ];
      final remote = JellyfinRemote(
        SourceConnection(
          id: "jf",
          server: "http://127.0.0.1:${http.port}",
          user: "hans",
        ),
        "pw",
      );
      await remote.check();
      final tracks = <TrackTags>[];
      await remote.load(tracks.addAll, () => false);
      expect(tracks.single.path, SourceLocation.build("jf", "a1.flac"));
      final videos = <TrackTags>[];
      await remote.loadVideos(videos.addAll, () => false);
      final lists = await remote.loadVideoPlaylists();
      expect(lists["L"], [
        SourceLocation.build("jf", "v1.mkv"),
        SourceLocation.build("jf", "nofile"),
      ]);
      await remote.setRating("a1.flac", 3);
      expect(remote.coverUrl("a1"), isNull);
      expect(await remote.streamUrl("a1.flac"), contains("/Items/a1/Download"));
      remote.close();
    },
  );
}
