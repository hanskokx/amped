import "dart:convert";
import "dart:io";
import "dart:ui" show Locale;

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

class _Remote extends RemoteLibrarySource {
  /// What the server has, once loaded.
  static List<TrackTags> tracks = const [];

  @override
  Future<void> check() async {}

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async => add(tracks);

  @override
  String streamUrl(String id) => "http://x/$id";

  @override
  void close() {}
}

class _Credentials implements RemoteCredentialStore {
  @override
  Future<RemoteLogin?> read(String server) async =>
      const RemoteLogin("token", "t");

  @override
  Future<void> write(String server, RemoteLogin login) async {}

  @override
  Future<void> delete(String server) async {}
}

class _Actions implements LibraryMenuActions {
  _Actions(this.sources, this.library, this.ratings, this.savedPlaylists);

  final List<String> calls = [];

  /// The kinds whose artwork the fake reports as being shown.
  final Set<LibraryArtworkKind> shown = {};

  /// The kinds [toggleArtwork] was called with.
  final List<LibraryArtworkKind> toggled = [];

  @override
  final Bookmarks bookmarks = Bookmarks(() => null);

  @override
  Future<void> bookmarkPaths(List<String> paths) async =>
      calls.add("bookmark ${paths.join(",")}");

  @override
  Future<void> openBookmarks(List<int> ids, {required bool play}) async =>
      calls.add("openBookmarks ${ids.join(",")} $play");

  @override
  int playsOf(String location) => 0;

  @override
  Future<void> renameBookmark(int id) async => calls.add("rename $id");

  @override
  Future<void> editBookmarkNote(int id) async => calls.add("note $id");

  @override
  Future<void> newBookmarkFolder(
    BookmarkKind kind, [
    List<int> ids = const [],
  ]) async => calls.add("new folder ${kind.name} ${ids.join(",")}");

  @override
  Future<void> renameBookmarkFolder(int id) async =>
      calls.add("rename folder $id");

  @override
  Future<void> exportBookmarks({BookmarkKind? kind, int? folderId}) async =>
      calls.add("export ${kind?.name} $folderId");

  @override
  final LibrarySourceManager sources;
  @override
  final MediaLibrary library;
  @override
  final Ratings ratings;
  @override
  final SavedPlaylists savedPlaylists;

  @override
  AppLocalizations get localizations =>
      lookupAppLocalizations(const Locale("en"));

  @override
  Future<void> openPaths(List<String> paths, {required bool play}) async =>
      calls.add("open $play ${paths.length}");

  @override
  void revealPaths(List<String> paths) => calls.add("reveal");

  @override
  void showEditMetadata(List<String> paths) => calls.add("edit");

  @override
  void unsubscribeServerPodcast(ServerPodcast podcast) =>
      calls.add("unsubscribe ${podcast.itemId}");

  @override
  void showFileInfo(List<String> paths) => calls.add("info");
  @override
  void showCollectionInfo(SourceCollection collection) =>
      calls.add("collection ${collection.title}");

  @override
  void editSource(RemoteSourceConfig source) =>
      calls.add("editSource ${source.id}");

  @override
  Future<void> removeSource(RemoteSourceConfig source) async =>
      calls.add("removeSource ${source.id}");

  @override
  bool artworkShown(LibraryArtworkKind kind) => shown.contains(kind);

  @override
  void toggleArtwork(LibraryArtworkKind kind) => toggled.add(kind);
  final panelsSet = <(String, bool)>[];
  @override
  void setPanelArtwork(String panel, bool shown) =>
      panelsSet.add((panel, shown));

  @override
  Future<void> addToSavedPlaylist(int? id, List<String> paths) async =>
      calls.add("add $id");

  @override
  Future<void> openSavedPlaylist(int id, {required bool play}) async =>
      calls.add("openSaved $id $play");

  @override
  Future<void> renameSavedPlaylist(int id) async => calls.add("rename");

  @override
  Future<void> duplicateSavedPlaylist(int id) async => calls.add("duplicate");

  @override
  Future<void> exportSavedPlaylist(int id) async => calls.add("export");

  @override
  Future<void> deleteSavedPlaylist(int id) async => calls.add("delete");

  @override
  void addSource(LibrarySourceKind kind) => calls.add("addSource ${kind.name}");
}

/// Every item with an action, depth first.
Iterable<NativeMenuItem> _leaves(List<NativeMenuItem> items) sync* {
  for (final item in items) {
    if (item.children.isNotEmpty) {
      yield* _leaves(item.children);
    } else if (item.onSelected != null) {
      yield item;
    }
  }
}

void main() {
  late LibrarySourceManager sources;
  late MediaLibrary library;
  late SavedPlaylists playlists;
  late MemoryTagCache cache;
  late _Actions shell;

  setUp(() async {
    cache = MemoryTagCache();
    library = MediaLibrary(readTags: (files) async => const []);
    sources = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: library,
      credentials: _Credentials(),
      remoteFactory: (config, password) => _Remote(),
    );
    playlists = SavedPlaylists();
    await playlists.open(cache);
    await playlists.create("Mix", const []);
    shell = _Actions(sources, library, Ratings(() => cache), playlists);
  });

  tearDown(() {
    sources.dispose();
    playlists.dispose();
  });

  group("a remote source's menu", () {
    late RemoteSourceConfig config;

    setUp(() async {
      config = await sources.addNavidrome(
        name: "Home",
        server: "http://127.0.0.1:1",
        user: "hans",
        password: "secret",
      );
    });

    test("is the same for the movies and shows of a server", () async {
      final plex = await sources.addPlex(
        name: "Films",
        server: "http://127.0.0.1:1",
        token: "t",
      );
      for (final kind in ["movies", "shows"]) {
        final items = LibraryMenu.sourceContext(
          shell,
          "$videoSourcePrefix${plex.id}:$kind",
        );
        expect(_leaves(items), hasLength(3), reason: kind);
      }
      final items = LibraryMenu.sourceContext(
        shell,
        "$videoSourcePrefix${plex.id}:movies",
      );
      _leaves(items).last.onSelected!();
      expect(shell.calls, ["removeSource ${plex.id}"]);
    });

    test("offers only the played marks that would change something", () async {
      String at(String item) => SourceLocation.build(config.id, item);
      _Remote.tracks = [
        TrackTags(at("new")),
        TrackTags(at("begun"), progress: 0.4),
        TrackTags(at("heard"), progress: 1),
      ];
      addTearDown(() => _Remote.tracks = const []);
      await sources.open(config.id);
      expect(sources.tagsOf(at("begun")), isNotNull);

      (bool, bool) offers(String item) => (
        LibraryMenu.offersPlayed(sources, [at(item)]),
        LibraryMenu.offersUnplayed(sources, [at(item)]),
      );
      // As (mark as played, mark as unplayed).
      expect(offers("new"), (true, false));
      expect(offers("begun"), (true, true));
      expect(offers("heard"), (false, true));
      expect(offers("unknown"), (true, true));
    });

    test("offers Refresh, Edit and Remove and runs them", () async {
      final items = LibraryMenu.sourceContext(shell, config.id);
      final labels = [
        for (final item in items)
          if (item.onSelected != null) item.label,
      ];
      expect(labels, ["Refresh", "Edit", "Remove"]);
      for (final item in _leaves(items).skip(1)) {
        item.onSelected!();
      }
      expect(shell.calls, [
        "editSource ${config.id}",
        "removeSource ${config.id}",
      ]);
    });

    test("is the same for the audiobooks of a server", () async {
      final items = LibraryMenu.sourceContext(
        shell,
        "$bookSourcePrefix${config.id}",
      );
      expect(_leaves(items), hasLength(3));
    });

    test("is empty for a source that is no server", () {
      expect(LibraryMenu.sourceContext(shell, localSourceId), isEmpty);
    });
  });

  test("a category's heading offers to add a source to it", () {
    for (final kind in [
      LibrarySourceKind.local,
      LibrarySourceKind.videos,
      LibrarySourceKind.remote,
      LibrarySourceKind.podcasts,
      LibrarySourceKind.audiobooks,
    ]) {
      final item = LibraryMenu.sectionContext(shell, kind).single;
      expect(item.label, "Add source...");
      item.onSelected!();
      expect(shell.calls.last, "addSource ${kind.name}");
    }
    for (final kind in [
      LibrarySourceKind.playlists,
      LibrarySourceKind.statistics,
      LibrarySourceKind.discs,
      LibrarySourceKind.radio,
    ]) {
      expect(LibraryMenu.sectionContext(shell, kind), isEmpty);
    }
  });

  test("a local track's menu offers everything and runs it", () {
    final items = LibraryMenu.context(shell, ["/a.mp3"]);
    for (final item in _leaves(items)) {
      item.onSelected!();
    }
    expect(
      shell.calls,
      containsAll([
        "open true 1",
        "open false 1",
        "add null",
        "add 1",
        "edit",
        "info",
        "reveal",
      ]),
    );
    expect(items.any((i) => i.label.startsWith("Remove")), isTrue);
  });

  test("a server's tracks have no files to remove, tag or reveal", () {
    final location = SourceLocation.build("navidrome-1", "s1");
    final items = LibraryMenu.context(shell, [location]);
    final labels = items.map((i) => i.label);
    expect(labels.any((l) => l.startsWith("Remove")), isFalse);
    for (final item in _leaves(items)) {
      item.onSelected!();
    }
    expect(shell.calls, isNot(contains("reveal")));
  });

  test("a server's track offers a generated playlist", () {
    final labels = LibraryMenu.context(shell, [
      SourceLocation.build("navidrome-1", "s1"),
    ]).map((i) => i.label);
    expect(labels, contains(shell.localizations.mlMenuGenerate));
  });

  test("a saved playlist offers one generated from its tracks", () async {
    await playlists.create("Seeds", const [SavedPlaylistItem("/a.mp3")]);
    await playlists.create("Stream", const [
      SavedPlaylistItem("http://radio.test/live"),
    ]);
    int id(String name) =>
        playlists.playlists.firstWhere((p) => p.name == name).id;
    List<String> labels(String name) => [
      for (final item in LibraryMenu.savedPlaylistContext(shell, id(name)))
        item.label,
    ];

    expect(labels("Seeds"), contains(shell.localizations.mlMenuGenerate));
    expect(
      labels("Stream"),
      isNot(contains(shell.localizations.mlMenuGenerate)),
    );
  });

  test("a server's music track offers Refresh", () async {
    final config = await sources.addNavidrome(
      name: "Home",
      server: "http://127.0.0.1:1",
      user: "hans",
      password: "secret",
    );
    final items = LibraryMenu.context(shell, [
      SourceLocation.build(config.id, "s1"),
    ]);
    // Running it would load the server, which is not there: the entry is
    // the point.
    expect(
      items.any(
        (item) =>
            item.label == shell.localizations.mlMenuRefreshSource &&
            item.onSelected != null,
      ),
      isTrue,
    );
  });

  test("podcast episodes can be marked played and refreshed", () async {
    final config = await sources.addAudiobookshelf(
      name: "Shelf",
      server: "http://shelf",
      token: "t",
    );
    final location = SourceLocation.build(config.id, "ep1");
    final items = LibraryMenu.context(shell, [location]);
    final before = items.length;
    for (final item in _leaves(items)) {
      item.onSelected!();
    }
    await Future<void>.delayed(Duration.zero);
    expect(before, greaterThan(5));
    expect(
      items.any((i) => i.label.toLowerCase().contains("played")),
      isTrue,
    );
  });

  test("an episode's information opens its details where it can", () async {
    final config = await sources.addAudiobookshelf(
      name: "Shelf",
      server: "http://shelf",
      token: "t",
    );
    final location = SourceLocation.build(config.id, "ep1");
    var shows = true;
    final asked = <String>[];
    final entry =
        LibraryMenu.context(
          shell,
          [location],
          showDetails: (path) {
            asked.add(path);
            return shows;
          },
        ).firstWhere(
          (item) => item.label == shell.localizations.viewEpisodeInfo(1),
        );
    entry.onSelected!();
    expect(asked, [location]);
    expect(shell.calls, isEmpty);
    // Where the view can't show it, the window does.
    shows = false;
    entry.onSelected!();
    expect(shell.calls, ["info"]);
  });

  test(
    "a subscribed podcast is checked for episodes or unsubscribed",
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen(
        (request) => request.response
          ..write(
            '<rss version="2.0"><channel><title>Show</title></channel></rss>',
          )
          ..close(),
      );
      final config = await sources.addPodcast(
        name: "Show",
        feed: "http://127.0.0.1:${server.port}/feed.xml",
      );
      final items = LibraryMenu.context(shell, [
        SourceLocation.build(config.id, "ep1"),
      ]);
      final labels = [for (final item in items) item.label];
      expect(labels, contains(shell.localizations.mlMenuRefreshPodcast));
      expect(
        shell.localizations.mlMenuRefreshPodcast,
        "Check for new episodes",
      );
      final unsubscribe = items.firstWhere(
        (item) => item.label == shell.localizations.mlMenuUnsubscribe,
      );
      // Last, after a line of its own.
      expect(items.last, unsubscribe);
      expect(items[items.length - 2], const NativeMenuItem.separator());
      unsubscribe.onSelected!();
      expect(shell.calls, ["removeSource ${config.id}"]);
    },
  );

  test("a server's podcast is checked for new episodes", () async {
    final checked = <String>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      if (request.uri.path.endsWith("/checknew")) {
        checked.add(request.uri.path);
      }
      request.response
        ..write(
          jsonEncode(switch (request.uri.path) {
            "/api/libraries" => {
              "libraries": [
                {"id": "p", "mediaType": "podcast"},
              ],
            },
            "/api/libraries/p/items" => {
              "results": [
                {"id": "show"},
              ],
            },
            _ => <String, Object>{},
          }),
        )
        ..close();
    });
    final real = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: library,
      credentials: _Credentials(),
    );
    addTearDown(real.dispose);
    final actions = _Actions(real, library, shell.ratings, playlists);
    final config = await real.addAudiobookshelf(
      name: "Shelf",
      server: "http://127.0.0.1:${server.port}",
      token: "t",
    );
    final items = LibraryMenu.context(actions, [
      SourceLocation.build(config.id, "show|ep1"),
    ]);
    items
        .firstWhere(
          (item) => item.label == shell.localizations.mlMenuRefreshPodcast,
        )
        .onSelected!();
    for (var i = 0; i < 100 && checked.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(checked, ["/api/podcasts/show/checknew"]);
  });

  test("a server's podcast is unsubscribed, with no info window", () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) {
      request.response
        ..write(
          jsonEncode(switch (request.uri.path) {
            "/api/libraries" => {
              "libraries": [
                {"id": "p", "mediaType": "podcast"},
              ],
            },
            "/api/libraries/p/items" => {
              "results": [
                {"id": "show"},
              ],
            },
            "/api/items/show" => {
              "id": "show",
              "media": {
                "metadata": {"title": "News"},
                "episodes": [
                  for (final id in ["a", "b"])
                    {
                      "id": id,
                      "title": id,
                      "audioFile": {"ino": id},
                    },
                ],
              },
            },
            _ => {"mediaProgress": <Object>[]},
          }),
        )
        ..close();
    });
    // Read by the real client, unlike the other sources here.
    final real = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: library,
      credentials: _Credentials(),
    );
    addTearDown(real.dispose);
    final actions = _Actions(real, library, shell.ratings, playlists);
    final config = await real.addAudiobookshelf(
      name: "Shelf",
      server: "http://127.0.0.1:${server.port}",
      token: "t",
    );
    await real.open(config.id);
    final items = LibraryMenu.context(actions, [
      SourceLocation.build(config.id, "show|a"),
      SourceLocation.build(config.id, "show|b"),
    ]);
    final labels = [for (final item in items) item.label];
    expect(labels.where((label) => label.contains("information")), isEmpty);
    items
        .firstWhere(
          (item) => item.label == shell.localizations.mlMenuUnsubscribe,
        )
        .onSelected!();
    expect(actions.calls, ["unsubscribe show"]);
  });

  test("tracks offer to show or hide the artwork of their kind", () {
    final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));
    final items = LibraryMenu.context(shell, ["/a.mp3"]);
    final show = items.firstWhere(
      (item) => item.label == l10n.mlMenuShowArtwork,
    );
    show.onSelected!();
    expect(shell.toggled, [LibraryArtworkKind.music]);

    shell.shown.add(LibraryArtworkKind.music);
    final hide = LibraryMenu.context(shell, ["/a.mp3"]).firstWhere(
      (item) => item.label == l10n.mlMenuHideArtwork,
    );
    hide.onSelected!();
    expect(shell.toggled, [
      LibraryArtworkKind.music,
      LibraryArtworkKind.music,
    ]);
  });

  test("a menu raised in a panel hides that panel's artwork alone", () {
    final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));
    LibraryMenu.context(
      shell,
      ["/a.mp3"],
      panel: (panel: PanelKeys.musicAlbums, shown: true),
    ).firstWhere((item) => item.label == l10n.mlMenuHideArtwork).onSelected!();
    expect(shell.panelsSet, [(PanelKeys.musicAlbums, false)]);
    expect(shell.toggled, isEmpty);
  });

  test("a podcast episode toggles the podcasts' artwork", () async {
    final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));
    final config = await sources.addAudiobookshelf(
      name: "Shelf",
      server: "http://shelf",
      token: "t",
    );
    final items = LibraryMenu.context(shell, [
      SourceLocation.build(config.id, "ep1"),
    ]);
    items
        .firstWhere((item) => item.label == l10n.mlMenuShowArtwork)
        .onSelected!();
    expect(shell.toggled, [LibraryArtworkKind.podcasts]);
  });

  test("the generate and rate menus run, and an empty selection is inert", () {
    final one = LibraryMenu.context(shell, ["/a.mp3"]);
    final rate = one.firstWhere((i) => i.label.startsWith("Rate"));
    expect(rate.children, hasLength(maxRating + 1));
    final none = LibraryMenu.ratingItems(
      shell.ratings,
      shell.localizations,
      const [],
    );
    expect(none.every((i) => i.onSelected == null), isTrue);

    final rated = <(List<String>, int)>[];
    final custom = LibraryMenu.ratingItems(
      shell.ratings,
      shell.localizations,
      ["/a", "/b"],
      onRate: (locations, stars) async => rated.add((locations, stars)),
    );
    expect(custom.first.label, "★" * maxRating);
    custom.first.onSelected!();
    expect(rated.single.$2, maxRating);
  });

  test("ratings are checked when shared and marked when they differ", () async {
    await shell.ratings.rate(["/a", "/b"], 3);
    final shared = LibraryMenu.ratingItems(
      shell.ratings,
      shell.localizations,
      ["/a", "/b"],
    );
    expect(shared.where((i) => i.checked).single.label, "★★★");
    await shell.ratings.rate(["/b"], 5);
    final mixed = LibraryMenu.ratingItems(
      shell.ratings,
      shell.localizations,
      ["/a", "/b"],
    );
    expect(mixed.where((i) => i.mixed), hasLength(2));
  });

  test("a saved playlist's menu runs its actions", () {
    for (final item in LibraryMenu.savedPlaylistContext(shell, 7)) {
      item.onSelected?.call();
    }
    expect(
      shell.calls,
      containsAll([
        "openSaved 7 true",
        "openSaved 7 false",
        "rename",
        "duplicate",
        "export",
        "delete",
      ]),
    );
  });

  test("a saved playlist's track can be bookmarked and hide artwork", () {
    final l10n = shell.localizations;
    List<String> labels(List<NativeMenuItem> items) => [
      for (final item in items) item.label,
    ];
    final row = labels(
      LibraryMenu.savedPlaylistContext(
        shell,
        7,
        tracks: ["/a.mp3"],
        artwork: (panel: "playlist", shown: true),
      ),
    );

    expect(row, contains(LibraryMenu.bookmarkLabel(l10n, 1)));
    expect(row.last, "Hide artwork");
    expect(
      labels(LibraryMenu.savedPlaylistContext(shell, 7)),
      isNot(contains(LibraryMenu.bookmarkLabel(l10n, 1))),
    );
  });

  group("bookmarks", () {
    NativeMenuItem? named(List<NativeMenuItem> items, String label) {
      for (final item in items) {
        if (item.label == label) return item;
      }
      return null;
    }

    Future<void> keep(String location, {int? seconds, String title = "Song"}) =>
        shell.bookmarks.add([
          Bookmark(
            location: location,
            title: title,
            kind: BookmarkKind.music,
            added: DateTime(2026),
            position: seconds == null ? null : Duration(seconds: seconds),
          ),
        ]);

    test("a server track has Bookmark item", () {
      const track = "amped-source://s/1";
      named(
        LibraryMenu.context(shell, const [track]),
        "Bookmark item",
      )!.onSelected!();

      expect(shell.calls, ["bookmark $track"]);
    });

    test("a local file's entry bookmarks it", () {
      named(
        LibraryMenu.context(shell, const ["/a.mp3", "/b.mp3"]),
        "Bookmark items",
      )!.onSelected!();

      expect(shell.calls, ["bookmark /a.mp3,/b.mp3"]);
    });

    test("an item with bookmarks has the submenu", () async {
      await keep("/a.mp3", seconds: 3723);
      await keep("/a.mp3", title: "Whole");

      final submenu = named(
        LibraryMenu.context(shell, const ["/a.mp3"]),
        "Bookmarks",
      )!;

      expect(submenu.children.map((i) => i.label), ["Whole", "1:02:03"]);
    });

    test("without any, or with several items selected, it has none", () async {
      await keep("/a.mp3");

      for (final paths in [
        ["/b.mp3"],
        ["/a.mp3", "/b.mp3"],
      ]) {
        expect(
          named(LibraryMenu.context(shell, paths), "Bookmarks"),
          isNull,
        );
      }
    });

    test("picking a position plays from there", () async {
      await keep("/a.mp3", seconds: 30);

      named(
        LibraryMenu.context(shell, const ["/a.mp3"]),
        "Bookmarks",
      )!.children.single.onSelected!();

      expect(shell.calls, [
        "openBookmarks ${shell.bookmarks.all.single.id} true",
      ]);
    });

    int idAt(String location) =>
        shell.bookmarks.all.singleWhere((b) => b.location == location).id;

    Iterable<String> labels(List<NativeMenuItem> items) => [
      for (final item in items) item.separator ? "-" : item.label,
    ];

    test("Rename and Edit note are for one bookmark", () async {
      await keep("/a.mp3");
      await keep("/b.mp3");
      final a = idAt("/a.mp3");

      final one = LibraryMenu.bookmarkContext(shell, [a]);
      expect(labels(one), [
        "Play item",
        "Enqueue item",
        "-",
        "Rename...",
        "Edit note...",
        "Move to folder",
        "-",
        "Remove",
      ]);
      named(one, "Rename...")!.onSelected!();
      named(one, "Edit note...")!.onSelected!();
      expect(shell.calls, ["rename $a", "note $a"]);

      final two = LibraryMenu.bookmarkContext(shell, [a, idAt("/b.mp3")]);
      expect(named(two, "Rename..."), isNull);
      expect(named(two, "Edit note..."), isNull);
      expect(LibraryMenu.bookmarkContext(shell, const []), isEmpty);
    });

    test("a Bookmarks row exports its section", () {
      LibraryMenu.bookmarkRowContext(
        shell,
        BookmarkKind.radio,
      ).single.onSelected!();

      expect(shell.calls, ["export radio null"]);
    });

    test("a folder is exported, but not an empty one", () async {
      final id = await shell.bookmarks.createFolder(BookmarkKind.music, "Mix");
      NativeMenuItem export() => named(
        LibraryMenu.bookmarkFolderContext(shell, id),
        "Export bookmarks...",
      )!;
      expect(export().enabled, isFalse);

      await keep("/a.mp3");
      await shell.bookmarks.move([idAt("/a.mp3")], id);
      expect(export().enabled, isTrue);
      export().onSelected!();

      expect(shell.calls, ["export null $id"]);
    });

    test("Play, Enqueue and Remove act on all of them", () async {
      await keep("/a.mp3");
      await keep("/b.mp3");
      final ids = [idAt("/a.mp3"), idAt("/b.mp3")];
      final menu = LibraryMenu.bookmarkContext(shell, ids);

      named(menu, "Play items")!.onSelected!();
      named(menu, "Enqueue items")!.onSelected!();
      expect(shell.calls, [
        "openBookmarks ${ids.join(",")} true",
        "openBookmarks ${ids.join(",")} false",
      ]);
      named(menu, "Remove")!.onSelected!();
      await pumpEventQueue();
      expect(shell.bookmarks.all, isEmpty);
    });

    test("Move to folder lists only folders of the kind", () async {
      await keep("/a.mp3");
      await shell.bookmarks.createFolder(BookmarkKind.music, "Mix");
      await shell.bookmarks.createFolder(BookmarkKind.radio, "Stations");
      final a = idAt("/a.mp3");

      final move = named(
        LibraryMenu.bookmarkContext(shell, [a]),
        "Move to folder",
      )!;
      expect(labels(move.children), ["New folder...", "None", "-", "Mix"]);

      named(move.children, "Mix")!.onSelected!();
      await pumpEventQueue();
      expect(
        shell.bookmarks.byId(a)!.folderId,
        shell.bookmarks.foldersOf(BookmarkKind.music).single.id,
      );
      named(move.children, "None")!.onSelected!();
      await pumpEventQueue();
      expect(shell.bookmarks.byId(a)!.folderId, isNull);
      named(move.children, "New folder...")!.onSelected!();
      expect(shell.calls, ["new folder music $a"]);
    });

    test("Delete folder keeps the bookmarks", () async {
      await keep("/a.mp3");
      await shell.bookmarks.createFolder(BookmarkKind.music, "Mix");
      final folder = shell.bookmarks.foldersOf(BookmarkKind.music).single.id;
      await shell.bookmarks.move([idAt("/a.mp3")], folder);

      final menu = LibraryMenu.bookmarkFolderContext(shell, folder);
      expect(labels(menu), ["Rename...", "Export bookmarks...", "Delete"]);
      named(menu, "Rename...")!.onSelected!();
      expect(shell.calls, ["rename folder $folder"]);
      named(menu, "Delete")!.onSelected!();
      await pumpEventQueue();

      expect(shell.bookmarks.foldersOf(BookmarkKind.music), isEmpty);
      expect(shell.bookmarks.all.single.folderId, isNull);
    });
  });
}
