import "dart:convert";
import "dart:io";

import "package:amped_jellyfin/amped_jellyfin.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:test/test.dart";

/// A Jellyfin server with [songCount] tracks, one movie and one user.
class _FakeJellyfin {
  _FakeJellyfin();

  final int songCount = 3;
  late final HttpServer _http;
  final List<Uri> requests = [];

  String get address => "http://127.0.0.1:${_http.port}";

  Future<void> start() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http.listen((request) async {
      requests.add(request.uri);
      Future<void> reply(Object body, [int status = HttpStatus.ok]) async {
        request.response
          ..statusCode = status
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(body));
        await request.response.close();
      }

      if (request.uri.path == "/Users/AuthenticateByName") {
        final body =
            jsonDecode(
                  await utf8.decoder.bind(request).join(),
                )
                as Map<String, dynamic>;
        if (body["Username"] != "hans" || body["Pw"] != "secret") {
          return reply({}, HttpStatus.unauthorized);
        }
        return reply({
          "AccessToken": "tok3n",
          "User": {"Id": "u1"},
        });
      }
      if (!(request.headers.value("Authorization") ?? "").contains(
        'Token="tok3n"',
      )) {
        return reply({}, HttpStatus.unauthorized);
      }
      final query = request.uri.queryParameters;
      if (request.uri.path == "/Users/u1/Items") {
        final types = query["IncludeItemTypes"];
        final start = int.parse(query["StartIndex"]!);
        final limit = int.parse(query["Limit"]!);
        if (types == "Audio") {
          return reply({
            "Items": [
              for (var i = start; i < songCount && i < start + limit; i++)
                {
                  "Id": "song$i",
                  "Name": "Song $i",
                  "AlbumArtist": i.isEven ? "Alpha" : "Beta",
                  "Album": "Album ${i % 2}",
                  "IndexNumber": i,
                  "ParentIndexNumber": 1,
                  "RunTimeTicks": (180 + i) * 10000000,
                  "Genres": ["Rock"],
                  "AlbumId": "album${i % 2}",
                  "AlbumPrimaryImageTag": "t",
                  "MediaSources": [
                    {
                      "Path": "/music/$i.${i == 2 ? "m4a" : "flac"}",
                      "Bitrate": 320000,
                      "MediaStreams": [
                        {"Type": "Audio", "Channels": 2},
                      ],
                    },
                  ],
                },
            ],
          });
        }
        if (types == "Movie,Episode") {
          return reply({
            "Items": [
              {
                "Id": "movie1",
                "Name": "A Movie",
                "RunTimeTicks": 6000 * 10000000,
                "Overview": "About things.",
                "UserData": {"PlaybackPositionTicks": 3000 * 10000000},
                "MediaSources": [
                  {"Path": "/movies/a.mkv"},
                ],
              },
            ],
          });
        }
        return reply({"Items": []});
      }
      await reply({}, HttpStatus.notFound);
    });
  }

  Future<void> close() => _http.close(force: true);
}

void main() {
  late _FakeJellyfin server;

  setUp(() async {
    server = _FakeJellyfin();
    await server.start();
  });

  tearDown(() => server.close());

  test("the server address is tidied", () {
    expect(JellyfinClient.normalizeServer(" nas:8096/ "), "http://nas:8096");
  });

  test("a wrong password is refused", () async {
    final client = JellyfinClient(
      server: server.address,
      user: "hans",
      password: "nope",
    );
    await expectLater(client.ping(), throwsA(isA<RemoteAuthException>()));
    client.close();
  });

  test("tracks and videos are read", () async {
    final client = JellyfinClient(
      server: server.address,
      user: "hans",
      password: "secret",
    );
    final tracks = <TrackTags>[];
    await client.tracks(onPage: tracks.addAll);
    expect(tracks.length, 3);
    final first = tracks.first;
    expect(first.path, "song0.flac");
    expect(first.title, "Song 0");
    expect(first.artist, "Alpha");
    expect(first.album, "Album 0");
    expect(first.duration, const Duration(seconds: 180));
    expect(first.bitrate, 320);
    expect(first.channels, 2);
    expect(first.genres, ["Rock"]);
    expect(first.imageUrl, contains("/Items/album0/Images/Primary"));
    expect(tracks.last.path, "song2.m4a");

    final videos = <TrackTags>[];
    await client.videos(onPage: videos.addAll);
    expect(videos.single.title, "A Movie");
    expect(videos.single.path, "movie1.mkv");
    expect(videos.single.progress, 0.5);
    expect(videos.single.description, "About things.");

    expect(
      Uri.parse(await client.streamUrl("song0.flac")).queryParameters,
      {"api_key": "tok3n"},
    );
    client.close();
  });

  /// A server that answers every request with [status] and [body].
  Future<String> answering(int status, String body) async {
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => other.close(force: true));
    other.listen(
      (request) => request.response
        ..statusCode = status
        ..write(body)
        ..close(),
    );
    return "http://127.0.0.1:${other.port}";
  }

  test("a failure says what the server said, else its status", () async {
    final said = JellyfinClient(
      server: await answering(
        400,
        '{"title": "Bad Request", "detail": "No user."}',
      ),
      user: "hans",
      password: "x",
    );
    await expectLater(
      said.ping(),
      throwsA(
        isA<JellyfinException>().having(
          (e) => e.message,
          "message",
          "No user.",
        ),
      ),
    );
    final silent = JellyfinClient(
      server: await answering(502, ""),
      user: "hans",
      password: "x",
    );
    await expectLater(
      silent.ping(),
      throwsA(
        isA<JellyfinException>().having(
          (e) => e.failure,
          "failure",
          const SourceFailure.problem(
            SourceProblem.serverAnswered,
            status: 502,
            reason: "Bad Gateway",
          ),
        ),
      ),
    );
  });
}
