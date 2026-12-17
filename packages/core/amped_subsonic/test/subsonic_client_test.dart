import "dart:convert";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_subsonic/amped_subsonic.dart";
import "package:crypto/crypto.dart";
import "package:test/test.dart";

/// A Navidrome that knows one user and [songCount] songs.
class _FakeServer {
  _FakeServer({this.songCount = 3});

  final int songCount;
  late final HttpServer _http;
  final List<Uri> requests = [];

  String get address => "http://127.0.0.1:${_http.port}";

  Future<void> start() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http.listen((request) {
      requests.add(request.uri);
      final query = request.uri.queryParameters;
      final expected = md5
          .convert(utf8.encode("secret${query["s"]}"))
          .toString();
      Map<String, dynamic> reply;
      if (query["u"] != "alice" || query["t"] != expected) {
        reply = {
          "status": "failed",
          "error": {"code": 40, "message": "Wrong username or password"},
        };
      } else if (request.uri.path.endsWith("/rest/ping")) {
        reply = {"status": "ok"};
      } else if (request.uri.path.endsWith("/rest/search3")) {
        final offset = int.parse(query["songOffset"]!);
        final size = int.parse(query["songCount"]!);
        reply = {
          "status": "ok",
          "searchResult3": {
            "song": [
              for (var i = offset; i < songCount && i < offset + size; i++)
                {
                  "id": "s$i",
                  "title": "Song $i",
                  "artist": i.isEven ? "Alpha" : "Beta",
                  "album": "Album ${i % 2}",
                  "track": i,
                  "discNumber": 1,
                  "duration": 180 + i,
                  "bitRate": 320,
                  "genre": "Rock",
                },
            ],
          },
        };
      } else {
        reply = {
          "status": "failed",
          "error": {"code": 70, "message": "Not found"},
        };
      }
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({"subsonic-response": reply}))
        ..close();
    });
  }

  Future<void> stop() => _http.close(force: true);
}

void main() {
  late _FakeServer server;

  setUp(() async {
    server = _FakeServer();
    await server.start();
  });

  tearDown(() => server.stop());

  SubsonicClient client({String password = "secret"}) => SubsonicClient(
    server: "${server.address}/",
    user: "alice",
    password: password,
    salt: "abc123",
  );

  test("source locations hold no secrets and parse back", () {
    final location = SourceLocation.build("navidrome-1", "id/with space");
    expect(location, startsWith("amped-source://navidrome-1/"));
    final parsed = SourceLocation.parse(location)!;
    expect(parsed.sourceId, "navidrome-1");
    expect(parsed.itemId, "id/with space");
    expect(SourceLocation.parse("http://x/y"), isNull);
    expect(SourceLocation.isSource("smb://nas/x"), isFalse);
  });

  test("signs requests with a token and never sends the password", () async {
    await client().ping();
    final query = server.requests.single.queryParameters;
    expect(query["s"], "abc123");
    expect(query["t"], md5.convert(utf8.encode("secretabc123")).toString());
    expect(query.containsKey("p"), isFalse);
    expect(server.requests.single.toString(), isNot(contains("secret")));
  });

  test("a wrong password is an auth error", () async {
    await expectLater(
      client(password: "nope").ping(),
      throwsA(isA<RemoteAuthException>()),
    );
  });

  test("something that is not a Subsonic server is reported", () async {
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    other.listen(
      (request) => request.response
        ..write("<html>")
        ..close(),
    );
    final bad = SubsonicClient(
      server: "127.0.0.1:${other.port}",
      user: "alice",
      password: "secret",
    );
    await expectLater(bad.ping(), throwsA(isA<SubsonicException>()));
    await other.close(force: true);
  });

  test("lists every song, a page at a time, with its tags", () async {
    await server.stop();
    server = _FakeServer(songCount: SubsonicClient.pageSize + 2);
    await server.start();
    final pages = <List<TrackTags>>[];
    await client().songs(onPage: pages.add);
    expect(pages.map((p) => p.length), [SubsonicClient.pageSize, 2]);
    final first = pages.first.first;
    expect(first.title, "Song 0");
    expect(first.artist, "Alpha");
    expect(first.album, "Album 0");
    expect(first.duration, const Duration(seconds: 180));
    expect(first.bitrate, 320);
    expect(first.genres, ["Rock"]);
    expect(first.path, contains("/rest/stream"));
    expect(first.path, contains("id=s0"));
    final named = <TrackTags>[];
    await client().songs(
      onPage: named.addAll,
      pathOf: (id) => "x://$id",
    );
    expect(named.first.path, "x://s0");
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
    SubsonicClient at(String server) =>
        SubsonicClient(server: server, user: "alice", password: "x");
    await expectLater(
      at(await answering(401, "Invalid credentials")).ping(),
      throwsA(
        isA<RemoteAuthException>().having(
          (e) => e.message,
          "message",
          "Invalid credentials",
        ),
      ),
    );
    await expectLater(
      at(await answering(500, "")).ping(),
      throwsA(
        isA<SubsonicException>().having(
          (e) => e.failure,
          "failure",
          const SourceFailure.problem(
            SourceProblem.serverAnswered,
            status: 500,
            reason: "Internal Server Error",
          ),
        ),
      ),
    );
  });
}
