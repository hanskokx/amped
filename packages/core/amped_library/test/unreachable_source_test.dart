import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Credentials implements RemoteCredentialStore {
  /// What stands in for reading the login; null while the store works.
  Future<RemoteLogin?> Function()? instead;

  @override
  Future<RemoteLogin?> read(String server) async =>
      instead?.call() ?? const RemoteLogin("ann", "pw");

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

  /// What the next reads wait for, one each: an error in one is what that read
  /// throws.
  final List<Future<void>> scripted = [];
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
    if (server.scripted.isNotEmpty) await server.scripted.removeAt(0);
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
  late _Credentials credentials;
  late LibrarySourceManager manager;
  late int changes;

  Future<void> start(
    RemoteSourceType type, {
    FolderKind kind = FolderKind.mixed,
    bool withVideos = true,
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
          settings: const SourceSettings(refreshInBackground: true),
        ).toJson(),
      ]),
    );
    manager = LibrarySourceManager(
      store: store,
      credentials: credentials,
      local: MediaLibrary(readTags: (files) async => const []),
      localVideos: withVideos
          ? MediaLibrary.videos(readTags: (files) async => const [])
          : null,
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

  setUp(() {
    server = _Server();
    credentials = _Credentials();
  });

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

  for (final type in [
    RemoteSourceType.navidrome,
    RemoteSourceType.soundcloud,
  ]) {
    test("${type.name} has no videos, so none are listed while it can't be "
        "reached", () async {
      await start(type);
      server.down = refused;
      await manager.open("home");
      expect(listed(remoteSectionId)!.error, isNotNull);
      expect(listed(videosSectionId), isNull);
    });
  }

  test("a refresh reads a server's videos again", () async {
    await start(RemoteSourceType.plex);
    await manager.open("home");
    await manager.openVideos("home");
    server.reads = 0;
    await manager.reload("home");
    expect(server.reads, 2);
  });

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

  for (final (kind, section) in [
    (FolderKind.music, remoteSectionId),
    (FolderKind.audiobooks, audiobooksSectionId),
    (FolderKind.movies, videosSectionId),
  ]) {
    group("with a refresh of ${kind.name} in the background", () {
      late Completer<void> retrying;

      setUp(() async {
        await start(RemoteSourceType.smb, kind: kind);
        server.down = refused;
        await manager.open("home");
        server
          ..down = null
          ..reads = 0;
        retrying = Completer<void>();
      });

      test("a try that is running is not doubled", () async {
        server.scripted.add(retrying.future);
        await wait(60);
        expect(server.reads, 1);
        await manager.refreshDue();
        expect(server.reads, 1);
        retrying.completeError(refused);
        await wait();
        expect(listed(section)!.error, isNull);
        expect(listed(section)!.library!.tracks, hasLength(2));
      });

      test("a try that fails later takes nothing away", () async {
        final refreshing = Completer<void>();
        server.scripted.addAll([refreshing.future, retrying.future]);
        final refreshed = manager.refreshDue();
        await wait(60);
        expect(server.reads, 2);
        refreshing.complete();
        await refreshed;
        expect(listed(section)!.error, isNull);
        retrying.completeError(refused);
        await wait();
        expect(listed(section)!.error, isNull);
        expect(listed(section)!.library!.tracks, hasLength(2));
        expect(server.reads, 2);
      });

      test("a read the user asked for that breaks off is said", () async {
        manager
          ..retryAfter = const Duration(hours: 1)
          ..retryEvery = const Duration(hours: 1);
        await manager.reload("home");
        final refreshing = Completer<void>();
        server.scripted.add(refreshing.future);
        final refreshed = manager.refreshDue();
        await wait(20);
        // The refresh ends while the user's read waits for the login.
        final login = Completer<RemoteLogin?>();
        credentials.instead = () => login.future;
        final reloading = manager.reload("home");
        await wait(20);
        credentials.instead = null;
        refreshing.complete();
        await refreshed;
        server
          ..down = refused
          ..breaksOff = true;
        login.complete(const RemoteLogin("ann", "pw"));
        await reloading;
        expect(listed(section)!.error?.english, "Connection refused");
        server
          ..down = null
          ..breaksOff = false;
        await manager.retry(listed(section)!.id);
        expect(listed(section)!.library!.tracks, hasLength(2));
      });
    });
  }

  test("a login refused for one thing is not asked for another", () async {
    await start(RemoteSourceType.jellyfin);
    server.videosDown = const RemoteAuthException("403");
    await manager.open("home");
    await manager.openVideos("home");
    expect(manager.needsLogin("home"), isFalse);
    expect(manager.needsLogin("${videoSourcePrefix}home:movies"), isTrue);
    expect(manager.needsLogin("gone"), isFalse);

    await start(RemoteSourceType.audiobookshelf);
    server.booksDown = const RemoteAuthException("403");
    await manager.open("home");
    await manager.openBooks("home");
    expect(manager.needsLogin("home"), isFalse);
    expect(manager.needsLogin("${bookSourcePrefix}home"), isTrue);
  });

  test("a store of logins that can't be read holds up no podcast", () async {
    final store = MemoryKeyValueStore();
    await store.setString(
      "amped.library_sources",
      jsonEncode([
        for (final type in [
          RemoteSourceType.navidrome,
          RemoteSourceType.podcast,
        ])
          RemoteSourceConfig(
            id: type.name,
            type: type,
            name: type.name,
            server: "https://${type.name}",
            user: "ann",
            settings: const SourceSettings(refreshInBackground: true),
          ).toJson(),
      ]),
    );
    credentials.instead = () async => throw const SourceException.problem(
      SourceProblem.passwordStoreUnavailable,
    );
    final read = <String>[];
    manager = LibrarySourceManager(
      store: store,
      credentials: credentials,
      local: MediaLibrary(readTags: (files) async => const []),
      remoteFactory: (config, password) {
        read.add(config.id);
        return _Remote(server, config);
      },
    );
    addTearDown(manager.dispose);
    await manager.restore();

    await manager.refreshDue();

    expect(read, ["podcast"]);
    expect(server.reads, 1);
  });

  test("without a place for videos, none are read", () async {
    await start(RemoteSourceType.plex, withVideos: false);
    server.down = refused;
    manager.startRefreshing(firstAfter: const Duration(hours: 1));
    await wait();
    expect(server.reads, 0);

    await start(
      RemoteSourceType.smb,
      kind: FolderKind.movies,
      withVideos: false,
    );
    await manager.refreshDue();
    expect(server.reads, 0);
  });

  for (final (how, read) in <(String, Future<RemoteLogin?> Function())>[
    ("gives nothing", () async => null),
    ("fails", () async => throw const FileSystemException("locked")),
  ]) {
    test("a store of logins that $how does not end the retries", () async {
      await start(RemoteSourceType.navidrome);
      server.down = refused;
      await manager.open("home");
      server
        ..down = null
        ..reads = 0;
      credentials.instead = read;
      await wait();
      expect(server.reads, 0);
      expect(listed(remoteSectionId)!.needsLogin, isFalse);
      expect(listed(remoteSectionId)!.error?.english, "Connection refused");
      credentials.instead = null;
      await wait();
      expect(listed(remoteSectionId)!.library!.tracks, hasLength(2));
    });
  }

  test("a store of logins that fails at first is tried again", () async {
    await start(RemoteSourceType.navidrome);
    credentials.instead = () async => throw const FileSystemException("locked");
    await manager.open("home");
    expect(listed(remoteSectionId)!.needsLogin, isFalse);
    expect(listed(remoteSectionId)!.error, isNotNull);
    credentials.instead = null;
    await wait();
    expect(listed(remoteSectionId)!.library!.tracks, hasLength(2));
  });

  // The binding fails a test that leaves a timer.
  testWidgets("sources read from the settings anew leave no retry", (
    tester,
  ) async {
    await start(RemoteSourceType.navidrome);
    manager.retryAfter = const Duration(hours: 1);
    server.down = refused;
    await manager.open("home");
    manager.startRefreshing(firstAfter: const Duration(hours: 1));
    await manager.restore();
    // What is only put together a little later.
    await tester.pump(const Duration(seconds: 1));
  });
}
