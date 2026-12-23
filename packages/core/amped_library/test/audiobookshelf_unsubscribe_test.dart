import "dart:convert";
import "dart:io";

import "package:amped_downloads/amped_downloads.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Store implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};
  @override
  Future<RemoteLogin?> read(String server) async => logins[server];
  @override
  Future<void> write(String server, RemoteLogin login) async =>
      logins[server] = login;
  @override
  Future<void> delete(String server) async => logins.remove(server);
}

class _Fetcher implements Downloader {
  @override
  Future<int> fetch(
    Uri url,
    File target, {
    required void Function(int received, int? total) onProgress,
    required bool Function() isCancelled,
  }) async {
    target.writeAsBytesSync([1, 2, 3]);
    return 3;
  }
}

void main() {
  late HttpServer http;
  late List<String> items;
  late List<String> deleted;
  late bool refuses;
  late Directory dir;
  late LibrarySourceManager manager;
  late DownloadManager downloads;

  setUp(() async {
    items = ["news", "other"];
    deleted = [];
    refuses = false;
    http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    http.listen((request) {
      final response = request.response;
      void json(Object body) => response
        ..write(jsonEncode(body))
        ..close();
      final path = request.uri.path;
      if (request.method == "DELETE") {
        if (refuses) {
          response
            ..statusCode = HttpStatus.forbidden
            ..close();
          return;
        }
        deleted.add("$path ${request.uri.queryParameters["hard"] ?? "soft"}");
        items.remove(path.split("/").last);
        response.close();
      } else if (path == "/api/libraries") {
        json({
          "libraries": [
            {"id": "p", "mediaType": "podcast"},
          ],
        });
      } else if (path == "/api/libraries/p/items") {
        json({
          "results": [
            for (final id in items) {"id": id},
          ],
        });
      } else if (path == "/api/me") {
        json({"mediaProgress": <Object>[]});
      } else {
        final id = path.split("/").last;
        json({
          "id": id,
          "media": {
            "metadata": {"title": "The $id"},
            "episodes": [
              for (final episode in ["a", "b"])
                {
                  "id": episode,
                  "title": "Episode $episode",
                  "audioFile": {"ino": "$id-$episode", "duration": 60},
                },
            ],
          },
        });
      }
    });
    dir = Directory.systemTemp.createTempSync("amped_unsubscribe");
    manager = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: _Store(),
    );
    downloads = DownloadManager(
      store: MemoryKeyValueStore(),
      directory: () async => dir,
      urlOf: (location) async => "http://audio/file",
      downloader: _Fetcher(),
    );
    await downloads.restore();
    manager.downloads = downloads;
    addTearDown(() {
      manager.dispose();
      downloads.dispose();
      http.close(force: true);
      dir.deleteSync(recursive: true);
    });
  });

  Future<MediaLibrary> open() async {
    final config = await manager.addAudiobookshelf(
      name: "Shelf",
      server: "http://127.0.0.1:${http.port}",
      token: "t",
    );
    await manager.open(config.id);
    return manager
        .sections(localLabel: "L")
        .firstWhere((section) => section.kind == LibrarySourceKind.podcasts)
        .sources
        .single
        .library!;
  }

  List<String> episodesOf(MediaLibrary library, String title) => [
    for (final track in library.tracks)
      if (track.album == title) track.path,
  ];

  test("an episode tells which podcast of the server it is of", () async {
    final library = await open();
    final podcast = manager.serverPodcastOf([
      episodesOf(library, "The news").first,
    ])!;
    expect((podcast.title, podcast.server), ("The news", "Shelf"));
    expect(podcast.episodes, episodesOf(library, "The news"));
    // Episodes of two podcasts are of neither.
    expect(
      manager.serverPodcastOf([for (final t in library.tracks) t.path]),
      isNull,
    );
  });

  test("unsubscribing keeps files and downloads unless asked", () async {
    final library = await open();
    final episodes = episodesOf(library, "The news");
    await manager.download(episodes);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final podcast = manager.serverPodcastOf(episodes)!;
    expect(manager.downloadsOfPodcast(podcast), (count: 2, bytes: 6));

    await manager.unsubscribeFromServer(
      podcast,
      deleteFiles: false,
      removeDownloads: false,
    );
    expect(deleted, ["/api/items/news soft"]);
    expect(episodesOf(library, "The news"), isEmpty);
    expect(episodesOf(library, "The other"), hasLength(2));
    expect(episodes.every(manager.isDownloaded), isTrue);
  });

  test("unsubscribing can delete the files and the downloads", () async {
    final library = await open();
    final episodes = episodesOf(library, "The news");
    await manager.download(episodes);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await manager.unsubscribeFromServer(
      manager.serverPodcastOf(episodes)!,
      deleteFiles: true,
      removeDownloads: true,
    );
    expect(deleted, ["/api/items/news 1"]);
    expect(episodes.any(manager.isDownloaded), isFalse);
  });

  test("a refusal keeps the podcast and its downloads", () async {
    final library = await open();
    final episodes = episodesOf(library, "The news");
    await manager.download(episodes);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    refuses = true;

    await expectLater(
      manager.unsubscribeFromServer(
        manager.serverPodcastOf(episodes)!,
        deleteFiles: true,
        removeDownloads: true,
      ),
      throwsA(isA<Exception>()),
    );
    expect(episodesOf(library, "The news"), hasLength(2));
    expect(episodes.every(manager.isDownloaded), isTrue);
  });
}
