import "dart:convert";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

KeyValueStore settings = MemoryKeyValueStore();

/// A Plex server with a music library of [songCount] tracks, a movie library,
/// and one valid token.
class _FakePlex {
  final int songCount = 3;
  late final HttpServer _http;
  final List<Uri> requests = [];

  String get address => "http://127.0.0.1:${_http.port}";

  Future<void> start() async {
    _http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _http.listen((request) {
      requests.add(request.uri);
      final query = request.uri.queryParameters;
      if (query["X-Plex-Token"] != "tok3n") {
        request.response
          ..statusCode = HttpStatus.unauthorized
          ..close();
        return;
      }
      Map<String, dynamic> container;
      if (request.uri.path == "/library/sections") {
        container = {
          "Directory": [
            {"key": "1", "type": "movie", "title": "Movies"},
            {"key": "2", "type": "artist", "title": "Music"},
          ],
        };
      } else if (request.uri.path == "/library/sections/2/all") {
        final offset = int.parse(query["X-Plex-Container-Start"]!);
        final size = int.parse(query["X-Plex-Container-Size"]!);
        container = {
          "Metadata": [
            for (var i = offset; i < songCount && i < offset + size; i++)
              {
                "ratingKey": "$i",
                "title": "Song $i",
                "grandparentTitle": i.isEven ? "Alpha" : "Beta",
                "parentTitle": "Album ${i % 2}",
                "index": i,
                "parentIndex": 1,
                "duration": 180000 + i * 1000,
                "Genre": [
                  {"tag": "Rock"},
                ],
                "Media": [
                  {
                    "bitrate": 320,
                    "audioChannels": 2,
                    "Part": [
                      {"key": "/library/parts/$i/1/file.mp3"},
                    ],
                  },
                ],
              },
          ],
        };
      } else {
        request.response
          ..statusCode = HttpStatus.notFound
          ..close();
        return;
      }
      request.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({"MediaContainer": container}))
        ..close();
    });
  }

  Future<void> stop() => _http.close(force: true);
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
  late _FakePlex server;

  setUp(() async {
    settings = MemoryKeyValueStore();
    server = _FakePlex();
    await server.start();
  });

  tearDown(() => server.stop());

  group("LibrarySourceManager", () {
    test(
      "a token the server refused is mended by giving it a new one",
      () async {
        final store = _MemoryStore();
        final manager = LibrarySourceManager(
          store: settings,
          local: MediaLibrary(readTags: (files) async => const []),
          credentials: store,
        );
        addTearDown(manager.dispose);
        final config = await manager.addPlex(
          name: "Plex",
          server: server.address,
          token: "tok3n",
        );
        // The server stops accepting what was saved.
        final saved = store.logins.entries.single;
        store.logins[saved.key] = RemoteLogin(
          saved.value.user,
          "${saved.value.password}-stale",
        );
        await manager.reload(config.id);
        expect(manager.needsLogin(config.id), isTrue);
        expect(manager.remoteOf("books:${config.id}")?.id, config.id);

        await expectLater(
          manager.edit(config.id, password: "nope"),
          throwsA(isA<RemoteAuthException>()),
        );
        expect(manager.needsLogin(config.id), isTrue);

        await manager.edit(config.id, password: "tok3n");

        expect(manager.needsLogin(config.id), isFalse);
        expect(manager.errorOf(config.id), isNull);
        expect(store.logins.values.single.password, "tok3n");
      },
    );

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

    Future<RemoteSourceConfig> add() =>
        manager.addPlex(name: "Plex", server: server.address, token: "tok3n");

    test("the Home user it presents as is kept, and kept on edit", () async {
      final config = await manager.addPlex(
        name: "Plex",
        server: server.address,
        token: "tok3n",
        account: "Kid",
      );
      expect(config.account, "Kid");
      expect(RemoteSourceConfig.fromJson(config.toJson()).account, "Kid");
      // An edit that does not switch user keeps it.
      await manager.edit(config.id, name: "Renamed");
      expect(manager.remotes.single.account, "Kid");
      await manager.edit(config.id, account: "Parent");
      expect(manager.remotes.single.account, "Parent");
    });

    test("a refused token adds nothing", () async {
      await expectLater(
        manager.addPlex(name: "Plex", server: server.address, token: "bad"),
        throwsA(isA<RemoteAuthException>()),
      );
      expect(manager.remotes, isEmpty);
      expect(store.logins, isEmpty);
    });

    test("an added server loads when opened and plays signed", () async {
      final config = await add();
      expect(config.type, RemoteSourceType.plex);
      final source = manager.sections(localLabel: "Local").last.sources.single;
      await manager.open(config.id);
      expect(manager.errorOf(config.id), isNull);
      expect(source.library!.tracks.length, 3);
      expect(source.library!.artists, ["Alpha", "Beta"]);

      final track = source.library!.tracks.first;
      expect(SourceLocation.isSource(track.path), isTrue);
      expect(track.path, isNot(contains("tok3n")));
      final url = Uri.parse(await manager.resolve(track.path));
      expect(url.path, "/library/parts/0/1/file.mp3");
      expect(url.queryParameters["X-Plex-Token"], "tok3n");

      await manager.remove(config.id);
      expect(store.logins, isEmpty);
    });

    test("editing with a new token reconnects", () async {
      final config = await add();
      await expectLater(
        manager.edit(config.id, password: "bad"),
        throwsA(isA<RemoteAuthException>()),
      );
      await manager.edit(config.id, name: "Den", password: "tok3n");
      expect(manager.remotes.single.name, "Den");
    });

    test("sources survive a restart", () async {
      await add();
      final again = LibrarySourceManager(
        store: settings,
        local: MediaLibrary(readTags: (files) async => const []),
        credentials: store,
      );
      await again.restore();
      expect(again.remotes.single.type, RemoteSourceType.plex);
      again.dispose();
    });
  });
}
