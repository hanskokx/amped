import "dart:async";

import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/mobile_library_view.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "mobile_harness.dart";

class _Bridge extends DeviceBridge {
  ({String id, String name})? picked;
  final Map<String, List<String>> files = {};
  int reads = 0;

  @override
  Future<({String id, String name})?> pickVideoFolder() async => picked;

  @override
  Future<List<String>?> videoFolderFiles(
    String id,
    Iterable<String> extensions,
  ) async {
    reads++;
    return files[id];
  }
}

/// A server that has one movie and one episode.
class _VideoRemote implements RemoteLibrarySource {
  int videoLoads = 0;

  @override
  Future<void> check() async {}

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async {}

  @override
  Future<void> loadVideos(
    void Function(List<TrackTags> videos) add,
    bool Function() isCancelled,
  ) async {
    videoLoads++;
    add(const [
      TrackTags("amped-source://x/v1", title: "Movie"),
      TrackTags(
        "amped-source://x/e1",
        artist: "X-Men '97",
        album: "Season 1",
        title: "Episode",
      ),
    ]);
  }

  @override
  FutureOr<String?> coverUrl(String id) => null;

  @override
  FutureOr<String> streamUrl(String id) => "http://x/$id";

  @override
  void close() {}
}

class _MemoryCredentials implements RemoteCredentialStore {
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
  late _Bridge bridge;
  late MemoryKeyValueStore store;
  late _VideoRemote connection;

  setUp(() {
    bridge = _Bridge();
    store = MemoryKeyValueStore();
    connection = _VideoRemote();
  });

  // A manager that lists the videos of its servers, as the phone's does, and
  // its connections stand in for the server's.
  LibrarySourceManager manager() => LibrarySourceManager(
    local: MediaLibrary(readTags: (files) async => const []),
    localVideos: MediaLibrary.videos(),
    credentials: _MemoryCredentials(),
    store: store,
    remoteFactory: (config, password) => connection,
  );

  testWidgets(
    "the server's movies and shows sit with the phone's folders under Videos",
    (tester) async {
      final sources = manager();
      addTearDown(sources.dispose);
      final h = (await tester.runAsync(
        () => MobileHarness.start(bridge: bridge, sources: sources),
      ))!;
      addTearDown(() => tester.runAsync(h.stop));
      bridge
        ..picked = (id: "/a", name: "Films")
        ..files["/a"] = ["/a/one.mp4"];
      await tester.runAsync(h.shell.videoFolders.add);
      final added = await tester.runAsync(
        () => sources.addPlex(
          name: "Plex",
          server: "http://127.0.0.1:1",
          token: "t",
        ),
      );
      final serverId = added!.id;
      // Nothing is listed for the server before it has videos.
      final before = mobileSections(
        h.shell,
      ).singleWhere((s) => s.id == videosSectionId);
      expect(before.sources, hasLength(1));
      expect(before.sources.single.label, "Films");

      await tester.runAsync(() => sources.openVideos(serverId));

      final section = mobileSections(
        h.shell,
      ).singleWhere((s) => s.id == videosSectionId);
      expect(section.kind, LibrarySourceKind.videos);
      expect(section.sources.map((s) => s.id), [
        "$videoSourcePrefix/a",
        allMoviesSourceId,
        allShowsSourceId,
        "$videoSourcePrefix$serverId:movies",
        "$videoSourcePrefix$serverId:shows",
      ]);
      // The phone's own folder comes first, with its own source.
      final [folder, movies, shows, serverMovies, serverShows] =
          section.sources;
      expect(folder.label, "Films");
      expect(folder.plainVideos, isTrue);
      expect(folder.library!.tracks.single.path, "/a/one.mp4");
      // The server's movies and shows, split as on the desktop.
      expect(
        serverMovies.library!.tracks.map((t) => t.path).toList(),
        ["amped-source://x/v1"],
      );
      expect(serverMovies.type, RemoteSourceType.plex);
      expect((serverMovies.movies, serverMovies.shows), (true, false));
      expect(
        serverShows.library!.tracks.map((t) => t.path).toList(),
        ["amped-source://x/e1"],
      );
      expect((serverShows.movies, serverShows.shows), (false, true));
      // The "All" sources hold the same items.
      expect(
        movies.library!.tracks.map((t) => t.path).toList(),
        ["amped-source://x/v1"],
      );
      expect(
        shows.library!.tracks.map((t) => t.path).toList(),
        ["amped-source://x/e1"],
      );
      // The folder's source still has its menu, as before.
      expect(folder.hasMenu, isTrue);
    },
  );

  testWidgets("the server is read again from the source's menu", (
    tester,
  ) async {
    final sources = manager();
    addTearDown(sources.dispose);
    final h = (await tester.runAsync(
      () => MobileHarness.start(bridge: bridge, sources: sources),
    ))!;
    addTearDown(() => tester.runAsync(h.stop));
    final added = await tester.runAsync(
      () => sources.addPlex(
        name: "Plex",
        server: "http://127.0.0.1:1",
        token: "t",
      ),
    );
    final serverId = added!.id;
    await tester.runAsync(() => sources.openVideos(serverId));

    await tester.pumpWidget(
      h.app(Scaffold(body: MobileLibraryView(shell: h.shell))),
    );
    // The library's own settings are read once, before anything is listed.
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(pumpEventQueue);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text("Videos"));
    await tester.pump(const Duration(seconds: 1));

    // The server's movies source is picked from the picker under Videos, and
    // its menu opens from the row's own button.
    await tester.tap(find.byKey(const ValueKey("source-picker")));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Plex - Movies"), findsOneWidget);
    await tester.tap(
      find.byKey(ValueKey("source-more:videos:$serverId:movies")),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(h.shell.localizations.mlMenuRefreshSource));
    await tester.pump();
    await tester.runAsync(pumpEventQueue);
    await tester.pump(const Duration(seconds: 1));
    // The server was read again, as the menu of the source does on the
    // desktop.
    expect(connection.videoLoads, 2);
  });

  testWidgets("the phone's own manager lists videos", (tester) async {
    final h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    // The phone's manager is given a videos library of its own, so the
    // videos of its servers are listed under Videos, as on the desktop.
    expect(h.shell.sources.localVideos, isNotNull);
  });
}
