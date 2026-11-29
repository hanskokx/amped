import "dart:convert";
import "dart:io";

import "package:amped/src/features/remote_source/classes/remote_source_type.dart";
import "package:amped/src/library/library_source_manager.dart";
import "package:amped/src/library/library_view.dart";
import "package:amped/src/library/media_library.dart";
import "package:amped/src/library/ratings.dart";
import "package:amped/src/player/tag_cache.dart";
import "package:amped/src/remote/remote_credentials.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_plex/amped_plex.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

/// What a fake server was asked, and with which body.
typedef _Call = ({String method, Uri uri, String body});

/// A server that answers like [answer] and remembers what it was asked.
class _FakeServer {
  _FakeServer(this.answer);

  /// The JSON to reply with, or an HTTP status to fail with.
  final Object Function(_Call call) answer;
  final List<_Call> calls = [];
  late final HttpServer _http;

  String get address => "http://127.0.0.1:${_http.port}";

  Future<void> start() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http.listen((request) async {
      final call = (
        method: request.method,
        uri: request.uri,
        body: await utf8.decoder.bind(request).join(),
      );
      calls.add(call);
      final reply = answer(call);
      request.response.statusCode = reply is int ? reply : HttpStatus.ok;
      if (reply is! int) request.response.write(jsonEncode(reply));
      await request.response.close();
    });
  }

  Future<void> close() => _http.close(force: true);
}

class _Credentials implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};

  @override
  Future<RemoteLogin?> read(String server) async => logins[server];

  @override
  Future<void> write(String server, RemoteLogin login) async =>
      logins[server] = login;

  @override
  Future<void> delete(String server) async => logins.remove(server);
}

/// A Navidrome with two songs, the first rated 3; [refuse] makes it refuse
/// new ratings.
class _Navidrome {
  bool refuse = false;
  late final server = _FakeServer((call) {
    Map<String, dynamic> ok([Map<String, dynamic> more = const {}]) => {
      "subsonic-response": {"status": "ok", ...more},
    };
    return switch (call.uri.pathSegments.last) {
      "setRating" => refuse ? HttpStatus.internalServerError : ok(),
      "search3" => ok({
        "searchResult3": {
          "song": [
            {"id": "s0", "title": "Rated", "userRating": 3},
            {"id": "s1", "title": "Unrated"},
          ],
        },
      }),
      _ => ok(),
    };
  });

  List<Map<String, String>> get ratings => [
    for (final call in server.calls)
      if (call.uri.path.endsWith("/setRating"))
        {
          "id": call.uri.queryParameters["id"]!,
          "rating": call.uri.queryParameters["rating"]!,
        },
  ];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test("a server's scale becomes one to five stars", () {
    expect(ratingStars(null), isNull);
    expect(ratingStars(0, outOf: 10), isNull);
    expect(ratingStars(-1, outOf: 10), isNull);
    expect(ratingStars(1, outOf: 10), 1);
    expect(ratingStars(7, outOf: 10), 4);
    expect(ratingStars(10, outOf: 10), 5);
    expect(ratingStars(3), 3);
  });

  test("the SQLite store keeps and removes ratings", () async {
    final directory = Directory.systemTemp.createTempSync("ratings_test");
    addTearDown(() => directory.deleteSync(recursive: true));
    final path = "${directory.path}/tags.sqlite";
    var cache = await SqliteTagCache.open(path);
    expect(await cache.ratings(), isEmpty);
    await cache.saveRatings(["/a.flac", "/b.flac"], 4);
    await cache.saveRatings(["/a.flac"], 2);
    await cache.saveRatings(["/b.flac"], 0);
    await cache.close();
    cache = await SqliteTagCache.open(path);
    addTearDown(cache.close);
    expect(await cache.ratings(), {"/a.flac": 2});
  });

  test("files are rated in the store, and read back from it", () async {
    final store = MemoryTagCache();
    final ratings = Ratings(() => store);
    var changes = 0;
    ratings.addListener(() => changes++);
    await ratings.rate(["/a.mp3"], 5);
    expect(ratings.ratingOf("/a.mp3"), 5);
    expect(store.stars, {"/a.mp3": 5});
    expect(changes, 1);
    final next = Ratings(() => store);
    await next.load();
    expect(next.ratingOf("/a.mp3"), 5);
    await next.rate(["/a.mp3"], 0);
    expect(next.ratingOf("/a.mp3"), 0);
    expect(store.stars, isEmpty);
  });

  test("a source that keeps ratings reads and writes them", () async {
    final navidrome = _Navidrome();
    await navidrome.server.start();
    addTearDown(navidrome.server.close);
    final store = MemoryTagCache();
    final sources = LibrarySourceManager(
      local: MediaLibrary(),
      credentials: _Credentials(),
    );
    addTearDown(sources.dispose);
    final config = await sources.addNavidrome(
      name: "Home",
      server: navidrome.server.address,
      user: "alice",
      password: "secret",
    );
    final ratings = Ratings(() => store, servers: sources);
    addTearDown(ratings.dispose);
    final rated = SourceLocation.build(config.id, "s0");
    final unrated = SourceLocation.build(config.id, "s1");

    // The source isn't loaded yet: rating loads it first.
    await ratings.rate([unrated], 4);
    expect(ratings.ratingOf(rated), 3);
    expect(ratings.ratingOf(unrated), 4);
    expect(navidrome.ratings, [
      {"id": "s1", "rating": "4"},
    ]);
    expect(store.stars, isEmpty, reason: "the server keeps it");

    await ratings.rate([rated], 0);
    expect(ratings.ratingOf(rated), 0);
    expect(navidrome.ratings.last, {"id": "s0", "rating": "0"});

    // What the server doesn't take stays as it was.
    navidrome.refuse = true;
    await ratings.rate([unrated], 1);
    expect(ratings.ratingOf(unrated), 4);
    expect(store.stars, isEmpty);
  });

  test("a podcast feed's episodes are rated in the store", () async {
    final sources = LibrarySourceManager(
      local: MediaLibrary(),
      credentials: _Credentials(),
    );
    addTearDown(sources.dispose);
    SharedPreferences.setMockInitialValues({
      "amped.library_sources": jsonEncode([
        RemoteSourceConfig(
          id: "feed",
          type: RemoteSourceType.podcast,
          name: "Feed",
          server: "http://127.0.0.1:1/feed",
          user: "feed",
        ).toJson(),
      ]),
    });
    await sources.restore(await SharedPreferences.getInstance());
    final store = MemoryTagCache();
    final ratings = Ratings(() => store, servers: sources);
    addTearDown(ratings.dispose);
    final episode = SourceLocation.build("feed", "episode");
    await ratings.rate([episode], 2);
    expect(ratings.ratingOf(episode), 2);
    expect(store.stars, {episode: 2});
  });

  test("Plex rates out of ten by rating key, and -1 removes", () async {
    final server = _FakeServer((call) => const <String, Object>{});
    await server.start();
    addTearDown(server.close);
    final client = PlexClient(server: server.address, token: "t");
    addTearDown(client.close);
    await client.setRating("42", 4);
    await client.setRating("42", 0);
    expect([for (final call in server.calls) call.method], ["PUT", "PUT"]);
    expect(server.calls.first.uri.path, "/:/rate");
    expect(server.calls.first.uri.queryParameters["key"], "42");
    expect(server.calls.first.uri.queryParameters["rating"], "8");
    expect(server.calls.last.uri.queryParameters["rating"], "-1");
  });

  test("Jellyfin saves the rating out of ten, and deletes it", () async {
    final server = _FakeServer(
      (call) => call.uri.path == "/Users/AuthenticateByName"
          ? {
              "AccessToken": "tok",
              "User": {"Id": "u1"},
            }
          : const <String, Object>{},
    );
    await server.start();
    addTearDown(server.close);
    final remote = createRemote(
      RemoteSourceConfig(
        id: "j",
        type: RemoteSourceType.jellyfin,
        name: "J",
        server: server.address,
        user: "hans",
      ),
      "secret",
    );
    addTearDown(remote.close);
    final ratings = remote as StoresRatings;
    await ratings.setRating("abc.flac", 3);
    await ratings.setRating("abc.flac", 0);
    final set = server.calls[1];
    expect(set.method, "POST");
    expect(set.uri.path, "/UserItems/abc/UserData");
    expect(set.uri.queryParameters["userId"], "u1");
    expect(jsonDecode(set.body), {"Rating": 6});
    final removed = server.calls[2];
    expect(removed.method, "DELETE");
    expect(removed.uri.path, "/UserItems/abc/Rating");
  });

  test("tracks sort by their stars, the unrated last", () {
    const tracks = [TrackTags("a"), TrackTags("b", rating: 2), TrackTags("c")];
    final stars = {"c": 5};
    List<String> order({required bool ascending}) => [
      for (final track in LibraryColumn.sorted(
        tracks,
        LibraryColumn.rating,
        ascending,
        ratingOf: (t) => stars[t.path] ?? t.rating ?? 0,
      ))
        track.path,
    ];
    expect(order(ascending: false), ["c", "b", "a"]);
    expect(order(ascending: true), ["b", "c", "a"]);
  });
}
