import "dart:convert";
import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:amped_soundcloud/amped_soundcloud.dart";
import "package:test/test.dart";

typedef _Handler = (int, Object?) Function(HttpRequest request);

/// A SoundCloud that answers each path with a handler a test registers.
class _Fake {
  final handlers = <String, _Handler>{};
  final paths = <String>[];
  final authorizations = <String?>[];
  late final HttpServer http;

  String get address => "http://127.0.0.1:${http.port}";

  Future<void> start() async {
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) async {
      paths.add(request.uri.toString());
      authorizations.add(request.headers.value("authorization"));
      final handler = handlers[request.uri.path];
      final (status, body) = handler == null
          ? (404, <String, Object?>{})
          : handler(request);
      request.response.statusCode = status;
      if (body is _Redirect) {
        request.response.headers.set("location", body.to);
      } else {
        request.response.write(jsonEncode(body));
      }
      await request.response.close();
    });
    handlers["/oauth/token"] = (_) => (
      200,
      {"access_token": "app-token", "expires_in": 3600},
    );
    handlers["/resolve"] = (_) => (200, {"urn": "soundcloud:users:9"});
  }
}

class _Redirect {
  const _Redirect(this.to);
  final String to;
}

Map<String, Object?> _track(
  Object id, {
  Map<String, Object?> extra = const {},
}) => {
  "id": id,
  "title": "Track $id",
  "duration": 90500,
  "genre": "Pop",
  "user": {"username": "artist"},
  ...extra,
};

void main() {
  late _Fake fake;

  setUp(() async {
    fake = _Fake();
    await fake.start();
  });
  tearDown(() => fake.http.close(force: true));

  SoundCloudClient client({OAuthTokens? tokens, String profile = "artist"}) =>
      SoundCloudClient(
        profile: profile,
        clientId: "id",
        clientSecret: "secret-${fake.http.port}",
        apiBase: fake.address,
        authBase: fake.address,
        tokens: tokens,
      );

  test("a profile is normalized to its URL", () {
    expect(
      SoundCloudClient.normalizeProfile("artist"),
      "https://soundcloud.com/artist",
    );
    expect(
      SoundCloudClient.normalizeProfile("www.soundcloud.com/artist/likes"),
      "https://soundcloud.com/artist",
    );
    expect(
      SoundCloudClient.normalizeProfile("https://soundcloud.com/a/b"),
      "https://soundcloud.com/a",
    );
    expect(
      SoundCloudClient.normalizeProfile("http://127.0.0.1:8/x/y"),
      "http://127.0.0.1:8/x",
    );
    expect(SoundCloudClient.normalizeProfile(" "), "");
    expect(
      SoundCloudClient.normalizeProfile("https://soundcloud.com"),
      "https://soundcloud.com",
    );
    expect(
      SoundCloudClient.redirectUriText(1234),
      "http://127.0.0.1:1234/callback",
    );
  });

  test("credentials round-trip, and a plain secret stays a secret", () {
    expect(SoundCloudCredentials.parse("plain").secret, "plain");
    expect(SoundCloudCredentials.parse("plain").tokens, isNull);
    expect(const SoundCloudCredentials("s").encode(), "s");
    expect(SoundCloudCredentials.parse("{broken").secret, "{broken");
    final tokens = OAuthTokens(
      accessToken: "a",
      refreshToken: "r",
      expires: DateTime.utc(2030),
    );
    final encoded = SoundCloudCredentials("s", tokens: tokens).encode();
    final back = SoundCloudCredentials.parse(encoded);
    expect(back.secret, "s");
    expect(back.tokens!.accessToken, "a");
    expect(back.tokens!.refreshToken, "r");
    final noTokens = SoundCloudCredentials.parse('{"secret": "x"}');
    expect(noTokens.secret, "x");
    expect(noTokens.tokens, isNull);
  });

  test("uploads and likes come page by page, once each", () async {
    fake.handlers["/users/soundcloud:users:9/tracks"] = (r) {
      expect(r.uri.queryParameters["limit"], "200");
      return (
        200,
        {
          "collection": [
            _track(1),
            _track("soundcloud:tracks:2"),
            _track(3, extra: {"access": "blocked"}),
            _track(4, extra: {"streamable": false}),
            {"title": "no id"},
          ],
          "next_href": "${fake.address}/users/soundcloud:users:9/tracks2",
        },
      );
    };
    fake.handlers["/users/soundcloud:users:9/tracks2"] = (_) => (
      200,
      [_track(5)],
    );
    fake.handlers["/users/soundcloud:users:9/likes/tracks"] = (_) => (
      200,
      {
        "collection": [_track(1), _track(6)],
        "next_href": "http://elsewhere.invalid/x",
      },
    );
    final pages = <List<TrackTags>>[];
    await client().tracks(onPage: pages.add, pathOf: (id) => "p://$id");
    final paths = pages.expand((p) => p).map((t) => t.path).toList();
    expect(paths, [
      "p://soundcloud:tracks:1",
      "p://soundcloud:tracks:2",
      "p://soundcloud:tracks:5",
      "p://soundcloud:tracks:6",
    ]);
    final first = pages.first.first;
    expect(first.title, "Track 1");
    expect(first.artist, "artist");
    expect(first.duration, const Duration(milliseconds: 90500));
    expect(first.genres, ["Pop"]);
    expect(fake.authorizations.last, "OAuth app-token");
    // The application's token was asked for once and cached.
    expect(fake.paths.where((p) => p.startsWith("/oauth/token")), hasLength(1));
  });

  test("a cancelled load stops before asking for a page", () async {
    fake.handlers["/users/soundcloud:users:9/tracks"] = (_) => (
      200,
      {
        "collection": [_track(1)],
      },
    );
    var calls = 0;
    await client().tracks(
      onPage: (_) {},
      pathOf: (id) => id,
      isCancelled: () => ++calls > 1,
    );
    expect(fake.paths.where((p) => p.contains("/tracks")), hasLength(1));
  });

  test("a bare numeric user id becomes a urn", () async {
    fake.handlers["/resolve"] = (_) => (200, {"id": 42});
    expect(await client().user(), "soundcloud:users:42");
  });

  test(
    "a signed-in client reads its own library and refreshes its token",
    () async {
      fake.handlers["/oauth/token"] = (_) => (
        200,
        {
          "access_token": "fresh",
          "refresh_token": "next",
          "expires_in": 3600,
        },
      );
      fake.handlers["/me"] = (_) => (200, {});
      fake.handlers["/me/tracks"] = (_) => (200, [_track(1)]);
      fake.handlers["/me/likes/tracks"] = (_) => (200, <Object>[]);
      final c = client(
        tokens: OAuthTokens(
          accessToken: "old",
          refreshToken: "r",
          expires: DateTime.utc(2000),
        ),
      );
      expect(c.signedIn, isTrue);
      expect(c.tokensChanged, isFalse);
      await c.check();
      expect(c.tokensChanged, isTrue);
      expect(c.tokens!.accessToken, "fresh");
      expect(fake.authorizations.last, "OAuth fresh");
      final got = <TrackTags>[];
      await c.tracks(onPage: got.addAll, pathOf: (id) => id);
      expect(got.single.path, "soundcloud:tracks:1");
      expect(fake.paths, isNot(contains(startsWith("/resolve"))));
    },
  );

  test("the stream URL is the best one offered", () async {
    fake.handlers["/tracks/soundcloud:tracks:1/streams"] = (_) => (
      200,
      {"hls_aac_160_url": "", "http_mp3_128_url": "http://s/x.mp3"},
    );
    expect(await client().streamUrl("soundcloud:tracks:1"), "http://s/x.mp3");
    fake.handlers["/tracks/soundcloud:tracks:2/streams"] = (_) => (
      200,
      {"other": "x"},
    );
    await expectLater(
      client().streamUrl("soundcloud:tracks:2"),
      throwsA(isA<SoundCloudException>()),
    );
  });

  test("a redirect within the API is followed", () async {
    fake.handlers["/tracks/t/streams"] = (_) =>
        (302, _Redirect("${fake.address}/streams-here"));
    fake.handlers["/streams-here"] = (_) => (200, {"hls_mp3_128_url": "u://x"});
    expect(await client().streamUrl("t"), "u://x");
  });

  test("a redirect without a location is stopped", () async {
    fake.handlers["/tracks/t/streams"] = (_) => (302, const _Redirect(""));
    await expectLater(
      client().streamUrl("t"),
      throwsA(isA<SoundCloudException>()),
    );
  });

  test("a body that is not JSON is reported", () async {
    fake.handlers["/oauth/token"] = (_) => (200, "not json {");
    await expectLater(client().user(), throwsA(isA<SoundCloudException>()));
  });

  test("an unreachable server is reported", () async {
    final port = fake.http.port;
    await fake.http.close(force: true);
    await expectLater(
      SoundCloudClient(
        profile: "a",
        clientId: "i",
        clientSecret: "s-down",
        apiBase: "http://127.0.0.1:$port",
        authBase: "http://127.0.0.1:$port",
      ).check(),
      throwsA(isA<SoundCloudException>()),
    );
  });

  group("SoundCloudRemote", () {
    test("lists tracks as source locations", () async {
      fake.handlers["/users/soundcloud:users:9/tracks"] = (_) => (
        200,
        [_track(1)],
      );
      fake.handlers["/users/soundcloud:users:9/likes/tracks"] = (_) => (
        200,
        <Object>[],
      );
      fake.handlers["/tracks/soundcloud:tracks:1/streams"] = (_) => (
        200,
        {"hls_aac_160_url": "https://s/1"},
      );
      final remote = SoundCloudRemote(
        const SourceConnection(id: "sc", server: "artist", user: "id"),
        "secret-remote",
        apiBase: fake.address,
        authBase: fake.address,
      );
      await remote.check();
      final got = <TrackTags>[];
      await remote.load(got.addAll, () => false);
      expect(
        got.single.path,
        SourceLocation.build("sc", "soundcloud:tracks:1"),
      );
      await remote.loadVideos((_) => fail("no videos"), () => false);
      expect(remote.coverUrl("x"), isNull);
      expect(await remote.streamUrl("soundcloud:tracks:1"), "https://s/1");
      expect(remote.refreshedPassword, isNull);
      remote.close();
    });

    test("a refreshed sign-in is handed back to be saved", () async {
      fake.handlers["/oauth/token"] = (_) => (
        200,
        {"access_token": "fresh", "refresh_token": "n", "expires_in": 3600},
      );
      fake.handlers["/me"] = (_) => (200, {});
      final saved = SoundCloudCredentials(
        "secret-r2",
        tokens: OAuthTokens(
          accessToken: "old",
          refreshToken: "r",
          expires: DateTime.utc(2000),
        ),
      ).encode();
      final remote = SoundCloudRemote(
        const SourceConnection(id: "sc", server: "artist", user: "id"),
        saved,
        apiBase: fake.address,
        authBase: fake.address,
      );
      await remote.check();
      final password = remote.refreshedPassword!;
      expect(
        SoundCloudCredentials.parse(password).tokens!.accessToken,
        "fresh",
      );
      remote.close();
    });
  });
}
