import "dart:convert";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

KeyValueStore settings = MemoryKeyValueStore();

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

class _MemoryStore implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};

  @override
  Future<RemoteLogin?> read(String server) async => logins[server];

  @override
  Future<void> write(String server, RemoteLogin login) async =>
      logins[server] = login;

  @override
  Future<void> delete(String server) async => logins.remove(server);
}

void main() {
  late _FakeJellyfin server;

  setUp(() async {
    settings = MemoryKeyValueStore();
    server = _FakeJellyfin();
    await server.start();
  });

  tearDown(() => server.close());

  group("LibrarySourceManager", () {
    late _MemoryStore store;
    late LibrarySourceManager manager;

    setUp(() {
      store = _MemoryStore();
      manager = LibrarySourceManager(
        store: settings,
        local: MediaLibrary(readTags: (files) async => const []),
        credentials: store,
      );
    });

    tearDown(() => manager.dispose());

    Future<RemoteSourceConfig> add() => manager.addJellyfin(
      name: "Jelly",
      server: server.address,
      user: "hans",
      password: "secret",
    );

    test("a refused password adds nothing", () async {
      await expectLater(
        manager.addJellyfin(
          name: "Jelly",
          server: server.address,
          user: "hans",
          password: "bad",
        ),
        throwsA(isA<RemoteAuthException>()),
      );
      expect(manager.remotes, isEmpty);
      expect(store.logins, isEmpty);
    });

    test("an added server loads when opened and plays signed", () async {
      final config = await add();
      expect(config.type, RemoteSourceType.jellyfin);
      final source = manager.sections(localLabel: "Local").last.sources.single;
      await manager.open(config.id);
      expect(manager.errorOf(config.id), isNull);
      expect(source.library!.tracks.length, 3);
      expect(source.library!.artists, ["Alpha", "Beta"]);

      final track = source.library!.tracks.first;
      expect(SourceLocation.isSource(track.path), isTrue);
      expect(track.path, isNot(contains("tok3n")));
      final url = Uri.parse(await manager.resolve(track.path));
      expect(url.path, "/Items/song0/Download");
      expect(url.queryParameters["api_key"], "tok3n");

      await manager.remove(config.id);
      expect(store.logins, isEmpty);
    });

    test("sources survive a restart", () async {
      await add();
      final again = LibrarySourceManager(
        store: settings,
        local: MediaLibrary(readTags: (files) async => const []),
        credentials: store,
      );
      await again.restore();
      expect(again.remotes.single.type, RemoteSourceType.jellyfin);
      again.dispose();
    });
  });
}
