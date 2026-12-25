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
  bool playlistsFail = false;
  bool addsFail = false;

  /// The music playlists by rating key, with their songs in order.
  final Map<String, ({String name, List<int> songs})> playlists = {
    "90": (name: "Road", songs: [2, 0]),
  };

  /// The rating keys of the playlists that are made by rules.
  final Set<String> smart = {};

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
      if (request.uri.path == "/identity") {
        container = {"machineIdentifier": "m1"};
      } else if (request.method == "PUT" &&
          request.uri.path.startsWith("/playlists/")) {
        const prefix =
            "server://m1/com.plexapp.plugins.library/library/metadata/";
        final uri = query["uri"]!;
        if (addsFail || !uri.startsWith(prefix)) {
          request.response
            ..statusCode = HttpStatus.badRequest
            ..close();
          return;
        }
        playlists[request.uri.pathSegments[1]]!.songs.addAll([
          for (final key in uri.substring(prefix.length).split(","))
            int.parse(key),
        ]);
        container = {};
      } else if (request.uri.path == "/playlists" &&
          query["playlistType"] == "audio") {
        if (playlistsFail) {
          request.response
            ..statusCode = HttpStatus.internalServerError
            ..close();
          return;
        }
        container = {
          "Metadata": [
            for (final entry in playlists.entries)
              {
                "ratingKey": entry.key,
                "title": entry.value.name,
                "smart": smart.contains(entry.key),
                // Plex's count of a smart playlist can be out of date.
                "leafCount": 22,
              },
          ],
        };
      } else if (request.uri.path.startsWith("/playlists/")) {
        final list = playlists[request.uri.pathSegments[1]];
        if (list == null) {
          request.response
            ..statusCode = HttpStatus.notFound
            ..close();
          return;
        }
        container = {
          "Metadata": [
            for (final i in list.songs)
              {
                "ratingKey": "$i",
                // Song 7 has no title, as an untagged file does.
                "title": i == 7 ? "" : "Song $i",
                "grandparentTitle": "Alpha",
                "Media": [
                  {
                    "Part": [
                      {
                        "key": "/library/parts/$i/1/file.mp3",
                        "file":
                            "/music/Alpha/alpha - Whole album. Vol. $i.flac",
                      },
                    ],
                  },
                ],
              },
          ],
        };
      } else if (request.uri.path == "/library/sections") {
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

    List<LibrarySource> serverPlaylists() => [
      for (final section in manager.sections(localLabel: "Local"))
        if (section.id == playlistsSectionId) ...section.sources,
    ];

    test("a playlist is listed, and read in its order when picked", () async {
      final config = await add();
      expect(serverPlaylists(), isEmpty);
      await manager.open(config.id);
      var list = serverPlaylists().single;
      expect(list.label, "Road");
      expect(list.type, RemoteSourceType.plex);
      expect(list.serverPlaylist!.tracks, isNull);
      expect(
        server.requests.where((u) => u.path == "/playlists/90/items"),
        isEmpty,
      );

      await manager.openPlaylist(config.id, "90");
      list = serverPlaylists().single;
      expect(
        [for (final t in list.serverPlaylist!.tracks!) t.title],
        ["Song 2", "Song 0"],
      );
      final path = list.serverPlaylist!.tracks!.first.path;
      expect(SourceLocation.parse(path)?.sourceId, config.id);
    });

    test("with two servers a playlist names its own", () async {
      final first = await add();
      final second = await manager.addPlex(
        name: "Attic",
        server: server.address,
        token: "tok3n",
      );
      await manager.open(first.id);
      await manager.open(second.id);
      expect(
        [for (final s in serverPlaylists()) s.label],
        ["Road · Plex", "Road · Attic"],
      );
      expect(serverPlaylists().first.serverPlaylist!.name, "Road");
    });

    test("a smart playlist that matches nothing is left out", () async {
      server.playlists["91"] = (name: "Recently Played", songs: []);
      server.playlists["92"] = (name: "All Music", songs: [0, 1]);
      server.playlists["93"] = (name: "To fill", songs: []);
      server.smart.addAll(["91", "92"]);
      final config = await add();
      await manager.open(config.id);
      expect(
        [for (final s in serverPlaylists()) s.label],
        ["Road", "All Music", "To fill"],
      );
    });

    test("a track with no title is named after its file", () async {
      server.playlists["94"] = (name: "Untitled", songs: [7]);
      final config = await add();
      await manager.open(config.id);
      final tracks = await manager.openPlaylist(config.id, "94");
      expect(tracks!.single.title, "Whole album. Vol. 7");
    });

    test("a reload reads the names again and drops the tracks", () async {
      final config = await add();
      await manager.open(config.id);
      await manager.openPlaylist(config.id, "90");
      server.playlists["91"] = (name: "Sea", songs: [1]);
      await manager.reload(config.id);
      expect([for (final s in serverPlaylists()) s.label], ["Road", "Sea"]);
      expect(serverPlaylists().first.serverPlaylist!.tracks, isNull);
    });

    test(
      "playlists are listed at startup, before a source is opened",
      () async {
        await add();
        expect(serverPlaylists(), isEmpty);
        manager.startRefreshing();
        for (var i = 0; i < 200 && serverPlaylists().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(serverPlaylists().single.label, "Road");
        // Only the playlists: the music still waits for the source to be read.
        expect(
          server.requests.where((u) => u.path == "/library/sections/2/all"),
          isEmpty,
        );
      },
    );

    test("tracks of the server are added to its playlist", () async {
      final config = await add();
      await manager.open(config.id);
      await manager.openPlaylist(config.id, "90");
      final path = [
        for (final section in manager.sections(localLabel: "Local"))
          for (final source in section.sources) ...?source.library?.tracks,
      ].firstWhere((t) => t.title == "Song 1").path;

      final added = await manager.addToPlaylist(config.id, "90", [
        path,
        "/music/local.mp3",
      ]);
      expect(added, 1);
      expect(serverPlaylists().single.serverPlaylist!.tracks, isNull);
      final read = await manager.openPlaylist(config.id, "90");
      expect([for (final t in read!) t.title], ["Song 2", "Song 0", "Song 1"]);
    });

    test("files the server does not have are not added", () async {
      final config = await add();
      await manager.open(config.id);
      expect(
        await manager.addToPlaylist(config.id, "90", ["/music/local.mp3"]),
        0,
      );
      expect(server.requests.where((u) => u.path == "/identity"), isEmpty);
    });

    test("a playlist made by rules takes no tracks", () async {
      server.smart.add("90");
      final config = await add();
      await manager.open(config.id);
      expect(serverPlaylists().single.serverPlaylist!.editable, isFalse);
    });

    test("a server that refuses the tracks says so", () async {
      server.addsFail = true;
      final config = await add();
      await manager.open(config.id);
      await manager.openPlaylist(config.id, "90");
      final path = serverPlaylists().single.serverPlaylist!.tracks!.first.path;
      await expectLater(
        manager.addToPlaylist(config.id, "90", [path]),
        throwsA(isA<SourceException>()),
      );
    });

    test("playlists that fail to list leave the music", () async {
      final config = await add();
      server.playlistsFail = true;
      await manager.open(config.id);
      expect(manager.errorOf(config.id), isNull);
      expect(serverPlaylists(), isEmpty);
      final source = manager.sections(localLabel: "Local").last.sources.single;
      expect(source.library!.tracks.length, 3);
    });

    test("a playlist that fails to read says why", () async {
      final config = await add();
      await manager.open(config.id);
      server.playlists.clear();
      await manager.openPlaylist(config.id, "90");
      final list = serverPlaylists().single;
      expect(list.serverPlaylist!.tracks, isNull);
      expect(list.error, isNotNull);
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
