import "dart:convert";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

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
  late HttpServer http;
  late List<String> episodes;

  setUp(() async {
    episodes = ["a"];
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) {
      final response = request.response;
      void json(Object body) => response
        ..write(jsonEncode(body))
        ..close();
      switch (request.uri.path) {
        case "/api/libraries":
          json({
            "libraries": [
              {"id": "p", "mediaType": "podcast"},
            ],
          });
        case "/api/libraries/p/items":
          json({
            "results": [
              {"id": "show"},
            ],
          });
        case "/api/me":
          json({"mediaProgress": <Object>[]});
        case "/api/items/show":
          json({
            "id": "show",
            "media": {
              "metadata": {"title": "News"},
              "episodes": [
                for (final id in episodes)
                  {
                    "id": id,
                    "title": "Episode $id",
                    "publishedAt": 1672574400000,
                    "audioFile": {"ino": id, "duration": 60},
                  },
              ],
            },
          });
        default:
          response
            ..statusCode = HttpStatus.notFound
            ..close();
      }
    });
  });

  tearDown(() => http.close(force: true));

  Future<(LibrarySourceManager, MediaLibrary, List<String>)> start({
    SourceSettings? settings,
  }) async {
    final announced = <String>[];
    final manager =
        LibrarySourceManager(
            store: MemoryKeyValueStore(),
            local: MediaLibrary(readTags: (files) async => const []),
            credentials: _MemoryStore(),
          )
          ..onNewEpisodes = (source, added) =>
              announced.add(added.map((e) => e.title).join(", "));
    addTearDown(manager.dispose);
    final config = await manager.addAudiobookshelf(
      name: "ABS",
      server: "http://127.0.0.1:${http.port}",
      token: "t",
      settings: settings,
    );
    await manager.open(config.id);
    final library = manager
        .sections(localLabel: "L")
        .firstWhere((section) => section.kind == LibrarySourceKind.podcasts)
        .sources
        .single
        .library!;
    return (manager, library, announced);
  }

  test(
    "a refresh of Audiobookshelf shows and announces a new episode",
    () async {
      final (manager, library, announced) = await start();
      expect(library.tracks, hasLength(1));
      episodes.add("b");
      await manager.refreshPodcasts();
      expect(library.tracks, hasLength(2));
      expect(announced, ["Episode b"]);
    },
  );

  test("the timer refreshes a source that is open on screen", () async {
    final (manager, library, announced) = await start();
    episodes.add("b");
    manager.startRefreshing(
      firstAfter: const Duration(milliseconds: 10),
      every: const Duration(milliseconds: 50),
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(library.tracks, hasLength(2));
    expect(announced, ["Episode b"]);
  });

  test("a source set not to notify still shows the new episode", () async {
    final (manager, library, announced) = await start(
      settings: const SourceSettings(notifyNewEpisodes: false),
    );
    episodes.add("b");
    await manager.refreshPodcasts();
    expect(library.tracks, hasLength(2));
    expect(announced, isEmpty);
  });
}
