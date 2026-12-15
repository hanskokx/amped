import "dart:convert";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_subsonic/amped_subsonic.dart";
import "package:test/test.dart";

/// A server answering every request with [body] as JSON, remembering paths.
Future<(String, List<Uri>)> serving(
  Object? Function(Uri uri) body, {
  bool closeDirectly = false,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  final seen = <Uri>[];
  server.listen((request) {
    seen.add(request.uri);
    request.response
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body(request.uri)))
      ..close();
  });
  return ("http://127.0.0.1:${server.port}", seen);
}

Map<String, Object?> ok([Map<String, Object?> extra = const {}]) => {
  "subsonic-response": {"status": "ok", ...extra},
};

Map<String, Object?> failed(Object? error) => {
  "subsonic-response": {"status": "failed", "error": error},
};

void main() {
  test("a server address is normalized", () {
    expect(
      SubsonicClient.normalizeServer(" music.example.com// "),
      "http://music.example.com",
    );
    expect(SubsonicClient.normalizeServer("https://a/b/"), "https://a/b");
    expect(SubsonicClient.normalizeServer(""), "");
    expect(SubsonicClient.newSalt(), hasLength(12));
  });

  test(
    "the remote lists tracks with source locations and rates songs",
    () async {
      final (address, seen) = await serving((uri) {
        if (uri.path.endsWith("search3")) {
          return ok({
            "searchResult3": {
              "song": [
                {
                  "id": 7,
                  "title": "T",
                  "duration": "61",
                  "track": "3",
                  "year": 1999.0,
                  "samplingRate": 44100,
                  "channelCount": 2,
                  "genre": "",
                  "userRating": 4,
                },
              ],
            },
          });
        }
        return ok();
      });
      final remote = SubsonicRemote(
        SourceConnection(id: "nd", server: address, user: "u"),
        "pw",
      );
      await remote.check();
      final tracks = <TrackTags>[];
      await remote.load(tracks.addAll, () => false);
      expect(tracks.single.path, SourceLocation.build("nd", "7"));
      expect(tracks.single.duration, const Duration(seconds: 61));
      expect(tracks.single.trackNumber, 3);
      expect(tracks.single.year, 1999);
      expect(tracks.single.sampleRate, 44100);
      expect(tracks.single.channels, 2);
      expect(tracks.single.genres, isEmpty);

      final videos = <TrackTags>[];
      await remote.loadVideos(videos.addAll, () => false);
      expect(videos, isEmpty);

      await remote.setRating("7", 5);
      final rating = seen.last;
      expect(rating.path, endsWith("setRating"));
      expect(rating.queryParameters["id"], "7");
      expect(rating.queryParameters["rating"], "5");

      expect(remote.streamUrl("7"), contains("/rest/stream"));
      expect(remote.streamUrl("7"), contains("format=raw"));
      expect(remote.coverUrl("7"), contains("getCoverArt"));
      expect(remote.coverUrl("7"), contains("size=600"));
      remote.close();
    },
  );

  test("a cancelled load asks the server for nothing", () async {
    final (address, seen) = await serving((_) => ok());
    final client = SubsonicClient(server: address, user: "u", password: "p");
    await client.songs(onPage: (_) => fail("no page"), isCancelled: () => true);
    expect(seen, isEmpty);
    client.close();
  });

  test("an answer without songs is an empty library", () async {
    final (address, _) = await serving((_) => ok({"searchResult3": {}}));
    final client = SubsonicClient(server: address, user: "u", password: "p");
    await client.songs(onPage: (_) => fail("no page"));
    client.close();
  });

  test("error codes 40, 41 and 44 are auth errors, others are not", () async {
    for (final code in [40, 41, 44]) {
      final (address, _) = await serving((_) => failed({"code": code}));
      final client = SubsonicClient(server: address, user: "u", password: "p");
      await expectLater(client.ping(), throwsA(isA<RemoteAuthException>()));
    }
    final (address, _) = await serving((_) => failed({"code": 70}));
    final client = SubsonicClient(server: address, user: "u", password: "p");
    await expectLater(
      client.ping(),
      throwsA(
        isA<SubsonicException>().having(
          (e) => e is RemoteAuthException,
          "is auth",
          isFalse,
        ),
      ),
    );
    final (other, _) = await serving((_) => failed("weird"));
    await expectLater(
      SubsonicClient(server: other, user: "u", password: "p").ping(),
      throwsA(isA<SubsonicException>()),
    );
    final (said, _) = await serving(
      (_) => failed({"code": 40, "message": "No"}),
    );
    await expectLater(
      SubsonicClient(server: said, user: "u", password: "p").ping(),
      throwsA(isA<RemoteAuthException>()),
    );
  });

  test("JSON that is no Subsonic response is reported", () async {
    final (address, _) = await serving((_) => [1, 2]);
    await expectLater(
      SubsonicClient(server: address, user: "u", password: "p").ping(),
      throwsA(isA<SubsonicException>()),
    );
  });

  test("an unreachable server is reported", () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final port = server.port;
    await server.close(force: true);
    await expectLater(
      SubsonicClient(
        server: "http://127.0.0.1:$port",
        user: "u",
        password: "p",
      ).ping(),
      throwsA(isA<SubsonicException>()),
    );
  });

  test("the exception constructors keep what they are given", () {
    expect(const SubsonicException("x").message, "x");
    expect(
      const SubsonicException.problem(SourceProblem.noAnswer).failure,
      isA<SourceFailure>(),
    );
  });
}
