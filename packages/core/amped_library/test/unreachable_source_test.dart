import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Credentials implements RemoteCredentialStore {
  @override
  Future<RemoteLogin?> read(String server) async =>
      const RemoteLogin("ann", "pw");

  @override
  Future<void> write(String server, RemoteLogin login) async {}

  @override
  Future<void> delete(String server) async {}
}

/// A server of any type, which can be out of reach.
class _Server {
  /// What every read throws; null while the server answers.
  Object? down;

  /// What only reading the books, or the videos, throws.
  Object? booksDown;
  Object? videosDown;

  /// Whether a read hands over its first items before it fails.
  bool breaksOff = false;

  /// Reads wait for this.
  Future<void>? gate;
  int reads = 0;
}

class _Remote extends RemoteLibrarySource implements HasBooks {
  _Remote(this.server, this.config);

  final _Server server;
  final RemoteSourceConfig config;

  Future<void> _read(
    String name,
    void Function(List<TrackTags> tracks) add,
    Object? down,
  ) async {
    server.reads++;
    await server.gate;
    void hand(int number) => add([
      TrackTags(SourceLocation.build(config.id, "$name$number"), title: name),
    ]);
    if (server.breaksOff) hand(1);
    // Whatever the test says is thrown.
    // ignore: only_throw_errors
    if (server.down ?? down case final error?) throw error;
    hand(1);
    hand(2);
  }

  @override
  Future<void> check() async {}

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) => _read("track", add, null);

  @override
  Future<void> loadBooks(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) => _read("book", add, server.booksDown);

  @override
  Future<void> loadVideos(
    void Function(List<TrackTags> videos) add,
    bool Function() isCancelled,
  ) => _read("movie", add, server.videosDown);

  @override
  String streamUrl(String id) => id;

  @override
  void close() {}
}

void main() {
  const refused = SocketException("Connection refused");
  late _Server server;
  late LibrarySourceManager manager;
  late int changes;

  Future<void> start(
    RemoteSourceType type, {
    FolderKind kind = FolderKind.mixed,
  }) async {
    final store = MemoryKeyValueStore();
    await store.setString(
      "amped.library_sources",
      jsonEncode([
        RemoteSourceConfig(
          id: "home",
          type: type,
          name: "Home",
          server: type.isShare ? "smb://nas/Music" : "https://home",
          user: "ann",
          kind: kind,
        ).toJson(),
      ]),
    );
    manager = LibrarySourceManager(
      store: store,
      credentials: _Credentials(),
      local: MediaLibrary(readTags: (files) async => const []),
      localVideos: MediaLibrary.videos(readTags: (files) async => const []),
      remoteFactory: (config, password) => _Remote(server, config),
    );
    addTearDown(manager.dispose);
    await manager.restore();
    changes = 0;
    manager
      ..retryAfter = const Duration(milliseconds: 20)
      ..retryEvery = const Duration(milliseconds: 20)
      ..addListener(() => changes++);
  }

  setUp(() => server = _Server());

  Future<void> wait([int milliseconds = 100]) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  LibrarySource? listed(String section) {
    for (final part in manager.sections(localLabel: "Local")) {
      if (part.id != section) continue;
      for (final source in part.sources) {
        if (source.id.contains("home")) return source;
      }
    }
    return null;
  }

  test("tries again after 15 seconds, then every 30", () async {
    await start(RemoteSourceType.plex);
    final fresh = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      credentials: _Credentials(),
      local: MediaLibrary(),
    );
    addTearDown(fresh.dispose);
    expect(fresh.retryAfter, const Duration(seconds: 15));
    expect(fresh.retryEvery, const Duration(seconds: 30));

    server.down = refused;
    manager.retryEvery = const Duration(hours: 1);
    await manager.open("home");
    await wait();
    expect(server.reads, 2);

    // Once it was reached, it starts over.
    server.down = null;
    await manager.retry("home");
    server.down = refused;
    await manager.reload("home");
    server.reads = 0;
    await wait();
    expect(server.reads, 1);
  });

  for (final (type, kind, section) in [
    for (final type in RemoteSourceType.values)
      if (!type.isShare)
        (
          type,
          FolderKind.mixed,
          type == RemoteSourceType.podcast ||
                  type == RemoteSourceType.audiobookshelf
              ? "podcasts"
              : remoteSectionId,
        )
      else ...[
        (type, FolderKind.music, remoteSectionId),
        (type, FolderKind.podcasts, "podcasts"),
        (type, FolderKind.audiobooks, audiobooksSectionId),
        (type, FolderKind.movies, videosSectionId),
      ],
  ]) {
    test("${type.name} of ${kind.name} comes back by itself, and only then "
        "changes", () async {
      await start(type, kind: kind);
      server.down = refused;
      await manager.open("home");
      final source = listed(section)!;
      expect(source.library, isNull);
      expect(source.error?.english, "Connection refused");
      expect(source.needsLogin, isFalse);

      // Nothing is said, emptied or marked as loading while it is tried.
      server.reads = 0;
      final seen = <(MediaLibrary?, SourceFailure?, bool)>{};
      manager.addListener(() {
        final now = listed(section)!;
        seen.add((now.library, now.error, manager.isLoading("home")));
      });
      await wait();
      expect(server.reads, greaterThan(1));
      expect(seen.difference({(null, source.error, false)}), isEmpty);

      server.down = null;
      await wait();
      expect(listed(section)!.error, isNull);
      expect(listed(section)!.library!.tracks, hasLength(2));
      server.reads = 0;
      await wait();
      expect(server.reads, 0);
    });
  }

  test("a read that breaks off each time never shows its part", () async {
    await start(RemoteSourceType.navidrome);
    server
      ..down = refused
      ..breaksOff = true;
    await manager.open("home");
    final errors = <SourceFailure?>{};
    manager.addListener(() => errors.add(listed(remoteSectionId)!.error));
    await wait();
    expect(errors, isNot(contains(null)));
  });

  test("tried by the user, it shows what comes as it comes", () async {
    await start(RemoteSourceType.navidrome);
    manager
      ..retryAfter = const Duration(hours: 1)
      ..retryEvery = const Duration(hours: 1);
    server.down = refused;
    await manager.open("home");
    final gate = Completer<void>();
    server
      ..down = null
      ..gate = gate.future;
    final retrying = manager.retry("home");
    await wait(20);
    // The reason stays until there is something in its place.
    expect(listed(remoteSectionId)!.error, isNotNull);
    gate.complete();
    await retrying;
    expect(listed(remoteSectionId)!.error, isNull);
    expect(listed(remoteSectionId)!.library!.tracks, hasLength(2));
  });

  test("a server that wants a login is not tried again", () async {
    await start(RemoteSourceType.jellyfin);
    server.down = refused;
    await manager.open("home");
    server.down = const RemoteAuthException("Wrong password");
    await wait();
    final source = listed(remoteSectionId)!;
    expect(source.needsLogin, isTrue);
    expect(source.error?.english, "Wrong password");
    server.reads = 0;
    await wait();
    expect(server.reads, 0);
  });

  test("an answer that never came is said in the app's words", () async {
    await start(RemoteSourceType.smb);
    server.down = TimeoutException("Future not completed");
    await manager.open("home");
    expect(
      listed(remoteSectionId)!.error,
      const SourceFailure.problem(SourceProblem.noAnswer),
    );
  });

  test("the audiobooks of a server fail and return on their own", () async {
    await start(RemoteSourceType.audiobookshelf);
    await manager.open("home");
    server.booksDown = refused;
    await manager.openBooks("home");
    final books = listed(audiobooksSectionId)!;
    expect(books.library, isNull);
    expect(books.error?.english, "Connection refused");
    // The podcasts stay.
    expect(listed("podcasts")!.error, isNull);
    expect(listed("podcasts")!.library!.tracks, hasLength(2));

    server.booksDown = null;
    await wait();
    expect(listed(audiobooksSectionId)!.error, isNull);
    expect(listed(audiobooksSectionId)!.library!.tracks, hasLength(2));
  });

  test("the audiobooks of a server can be tried again by hand", () async {
    await start(RemoteSourceType.audiobookshelf);
    manager.retryAfter = const Duration(hours: 1);
    server.booksDown = refused;
    await manager.openBooks("home");
    server.booksDown = null;
    await manager.retry("${bookSourcePrefix}home");
    expect(listed(audiobooksSectionId)!.library!.tracks, hasLength(2));
  });

  test("a new address reads the audiobooks that failed too", () async {
    await start(RemoteSourceType.audiobookshelf);
    manager.retryAfter = const Duration(hours: 1);
    server.booksDown = refused;
    await manager.openBooks("home");
    server.booksDown = null;
    await manager.edit("home", server: "https://other");
    expect(listed(audiobooksSectionId)!.error, isNull);
    expect(listed(audiobooksSectionId)!.library!.tracks, hasLength(2));
  });

  test("a server's movies missed at the start are found later", () async {
    await start(RemoteSourceType.plex);
    server.down = refused;
    manager.startRefreshing(firstAfter: const Duration(hours: 1));
    await wait();
    expect(listed(videosSectionId), isNull);
    server.down = null;
    await wait(500);
    expect(listed(videosSectionId)!.library!.tracks, hasLength(2));
  });

  test("movies that were read stay when the music can't be", () async {
    await start(RemoteSourceType.plex);
    await manager.openVideos("home");
    await wait(400);
    manager.retryAfter = const Duration(hours: 1);
    server.down = refused;
    await manager.open("home");
    expect(listed(remoteSectionId)!.error, isNotNull);
    final movies = listed(videosSectionId)!;
    expect(movies.error, isNull);
    expect(movies.library!.tracks, hasLength(2));
  });

  test("a server's movies are tried again, and signed in to, from their own "
      "place", () async {
    await start(RemoteSourceType.plex);
    manager
      ..retryAfter = const Duration(hours: 1)
      ..retryEvery = const Duration(hours: 1);
    server.down = const RemoteAuthException("No");
    await manager.open("home");
    var movies = listed(videosSectionId)!;
    expect(movies.needsLogin, isTrue);
    expect(manager.serverOf(movies.id)?.id, "home");
    server.down = refused;
    await manager.retry("home");
    movies = listed(videosSectionId)!;
    expect((movies.library, movies.needsLogin), (null, false));
    server.down = null;
    await manager.retry(movies.id);
    await wait(400);
    expect(listed(videosSectionId)!.library!.tracks, hasLength(2));
  });

  test("a refresh in the background that fails changes nothing", () async {
    await start(RemoteSourceType.podcast);
    await manager.open("home");
    server.down = refused;
    changes = 0;
    server.reads = 0;
    await manager.refreshPodcasts();
    await wait();
    expect(server.reads, 1);
    expect(changes, 0);
    expect(listed("podcasts")!.library!.tracks, hasLength(2));
  });

  test("a source taken away is not tried again", () async {
    await start(RemoteSourceType.plex);
    server.down = refused;
    await manager.open("home");
    await manager.remove("home");
    server.reads = 0;
    await wait();
    expect(server.reads, 0);
    await manager.retry("home");
    expect(server.reads, 0);
  });
}
