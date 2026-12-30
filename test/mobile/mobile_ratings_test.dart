import "package:amped/src/mobile/mobile_library_view.dart";
import "package:amped/src/mobile/mobile_menu_sheet.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "test_persistence.dart";

KeyValueStore settings = MemoryKeyValueStore();

class _Skins extends ChangeNotifier implements SkinManager {
  _Skins(this.current);

  @override
  final Skin current;

  @override
  void followShades(bool Function(SkinWindow window) isShaded) =>
      current.followShades(isShaded);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Credentials implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};

  @override
  Future<RemoteLogin?> read(String server) async => logins[server];
  @override
  Future<void> write(String server, RemoteLogin login) async =>
      logins[server] = login;
  @override
  Future<void> delete(String server) async => logins.remove(server);
}

/// A server with two songs, the second rated 4, which keeps ratings unless
/// it [refuse]s them.
class _Server implements RemoteLibrarySource, StoresRatings {
  _Server(this.id);

  final String id;
  static bool refuse = false;
  static final List<(String, int)> saved = [];

  @override
  Future<void> check() async {}

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async => add([
    TrackTags(
      SourceLocation.build(id, "a"),
      artist: "Band",
      album: "Record",
      title: "Plain",
      trackNumber: 1,
    ),
    TrackTags(
      SourceLocation.build(id, "b"),
      artist: "Band",
      album: "Record",
      title: "Favorite",
      trackNumber: 2,
      rating: 4,
    ),
  ]);

  @override
  Future<void> setRating(String id, int stars, {String? ratingId}) async {
    if (refuse) throw StateError("no");
    saved.add((id, stars));
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late MobileShell shell;
  late AppLocalizations text;
  final libraryText = lookupLibraryBrowserLocalizations(const Locale("en"));
  late String source;
  late _Skins skins;

  setUp(() async {
    if (Injector.instance.isRegistered<KeyValueStore>()) {
      await Injector.instance.unregister<KeyValueStore>();
    }
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    settings = MemoryKeyValueStore();
    _Server.refuse = false;
    _Server.saved.clear();
    text = await AppLocalizations.delegate.load(const Locale("en"));
    final sources = LibrarySourceManager(
      store: settings,
      local: MediaLibrary(),
      credentials: _Credentials(),
      remoteFactory: (config, password) => _Server(config.id),
    );
    source = (await sources.addNavidrome(
      name: "Home",
      server: "http://home.example",
      user: "u",
      password: "p",
    )).id;
    skins = _Skins(
      ClassicSkin(const SkinInfo(name: "Base"), await loadBaseSkin()),
    );
    final phonePlayer = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
      playlist: Playlist()..tagCache = MemoryTagCache(),
    );
    MobileServices.register(
      player: phonePlayer,
      sources: sources,
    );
    shell = MobileShell(
      player: phonePlayer,
      skins: skins,
      localizations: text,
      persistence: scratchPersistence(phonePlayer),
    );
    await sources.open(source);
  });

  String song(String item) => SourceLocation.build(source, item);

  NativeMenuItem rateMenu(String location) => NativeMenuItem(
    label: "rate",
    children: shell.ratingItems([location]),
  );

  test("the choices are five stars down to none, the current one ticked", () {
    final choices = rateMenu(song("b")).children;
    expect(
      [for (final item in choices) item.label],
      ["★★★★★", "★★★★", "★★★", "★★", "★", libraryText.noRating],
    );
    expect(
      [
        for (final item in choices)
          if (item.checked) item.label,
      ],
      [
        "★★★★",
      ],
    );
    expect(touchMenuItems(choices), hasLength(6));
  });

  test("items rated differently are each marked, none ticked", () {
    final choices = shell.ratingItems([song("a"), song("b")]);
    expect(choices.where((item) => item.checked), isEmpty);
    expect(
      [
        for (final item in choices)
          if (item.mixed) item.label,
      ],
      [
        "★★★★",
        libraryText.noRating,
      ],
    );
  });

  test("a server's item is rated on the server", () async {
    await shell.rate([song("a")], 5);
    expect(_Server.saved, [("a", 5)]);
    expect(shell.ratings.ratingOf(song("a")), 5);
  });

  test("a file's rating is kept on the phone", () async {
    await shell.rate(["/music/a.mp3"], 3);
    expect(_Server.saved, isEmpty);
    expect(shell.ratings.ratingOf("/music/a.mp3"), 3);
    final store = shell.player.playlist.tagCache! as MemoryTagCache;
    expect(store.stars, {"/music/a.mp3": 3});
  });

  test("adding and playlist files are the playlist window's to offer", () {
    List<String> labels(ClassicMenu menu) => [
      for (final item in shell.menuItems(menu)) item.label,
    ];
    final add = [
      text.addFiles,
      text.addFolder,
      text.addUrl,
    ];
    final files = [text.savePlaylist, text.openPlaylist];
    for (final label in [...add, ...files]) {
      expect(labels(ClassicMenu.main), isNot(contains(label)));
    }
    expect(labels(ClassicMenu.main), contains(text.mediaLibrary));
    expect(labels(ClassicMenu.playlistAdd), add);
    expect(labels(ClassicMenu.playlistList), containsAll(files));
  });

  test("the playlist's track menu rates the selected tracks", () async {
    await shell.player.playlist.add(["/music/a.mp3", "/music/b.mp3"]);
    shell.player.playlist.select({1});
    final rate = shell
        .menuItems(ClassicMenu.playlistContext)
        .singleWhere((item) => item.label == text.rateItems);
    rate.children.firstWhere((item) => item.label == "★★").onSelected!();
    await pumpEventQueue();
    expect(shell.ratings.ratingOf("/music/b.mp3"), 2);
    expect(shell.ratings.ratingOf("/music/a.mp3"), 0);
  });

  testWidgets("the track menu knows a rating not loaded yet in this run", (
    tester,
  ) async {
    // A new run: the playlist has the track, its source isn't loaded.
    final sources = LibrarySourceManager(
      store: settings,
      local: MediaLibrary(),
      credentials: shell.sources.credentials,
      remoteFactory: (config, password) => _Server(config.id),
    );
    await tester.runAsync(() async {
      await sources.restore();
    });
    final phonePlayer = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    MobileServices.register(
      player: phonePlayer,
      sources: sources,
    );
    final again = MobileShell(
      player: phonePlayer,
      skins: skins,
      localizations: text,
      persistence: scratchPersistence(phonePlayer),
    );
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: again.navigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(),
      ),
    );
    await tester.runAsync(() async {
      await again.player.playlist.add([song("b")]);
    });
    again.player.playlist.select({0});
    expect(again.ratings.ratingOf(song("b")), 0);

    again.showMenu(ClassicMenu.playlistContext, null);
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text.rateItems));
    await tester.pumpAndSettle();
    final ticked = find.ancestor(
      of: find.byIcon(Icons.check),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: ticked, matching: find.text("★★★★")),
      findsOneWidget,
    );
  });

  Future<void> pumpLibrary(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        scaffoldMessengerKey: shell.messengerKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: MobileLibraryView(shell: shell)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets("the library sorts the best rated first, with their stars", (
    tester,
  ) async {
    await pumpLibrary(tester);
    expect(find.textContaining("★★★★"), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey("library-view")));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(ValueKey("view-sort:${libraryText.mlColumnRating}")),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text("Favorite")).dy,
      lessThan(tester.getTopLeft(find.text("Plain")).dy),
    );
  });

  testWidgets("a track's menu rates it, and its row shows it", (
    tester,
  ) async {
    await pumpLibrary(tester);
    // The "⋯" level with the track's title.
    final at = tester.getCenter(find.text("Plain")).dy;
    final more = find.byIcon(Icons.more_horiz);
    await tester.tap(
      (tester.getCenter(more.first).dy - at).abs() <
              (tester.getCenter(more.last).dy - at).abs()
          ? more.first
          : more.last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(text.mlMenuRate(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text("★★★★★"));
    await tester.pumpAndSettle();
    // The write to the server is queued behind one made outside the test's
    // fake clock.
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
    expect(_Server.saved, [("a", 5)]);
    expect(find.textContaining("★★★★★"), findsOneWidget);
  });

  testWidgets("a rating the server refuses is taken back, and said", (
    tester,
  ) async {
    await pumpLibrary(tester);
    _Server.refuse = true;
    await tester.runAsync(() => shell.rate([song("b")], 1));
    await tester.pump();
    expect(shell.ratings.ratingOf(song("b")), 4);
    expect(find.text(text.mobileRatingFailed), findsOneWidget);
  });
}
