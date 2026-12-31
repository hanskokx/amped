import "dart:async";
import "dart:io";
import "dart:math" as math;

import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/device_music.dart";
import "package:amped/src/mobile/mobile_app.dart";
import "package:amped/src/mobile/mobile_library_frame.dart";
import "package:amped/src/mobile/mobile_library_view.dart";
import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:amped/src/mobile/mobile_preferences_page.dart";
import "package:amped/src/mobile/mobile_services.dart";
import "package:amped/src/mobile/mobile_shell.dart";
import "package:amped/src/mobile/mobile_sources_page.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/rendering.dart" show RenderParagraph;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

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

/// A phone that may read its Music library, which has no songs.
class _Bridge extends DeviceBridge {
  @override
  Future<bool> musicAccess() async => true;

  @override
  Future<List<Map<String, Object?>>> musicSongs() async => const [];
}

/// A server with three songs by two artists.
class _Server implements RemoteLibrarySource {
  _Server(this.id);

  final String id;

  /// How often the songs were asked for.
  static int loads = 0;

  /// Whether the server has no songs.
  static bool empty = false;

  @override
  Future<void> check() async {}

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async {
    loads++;
    if (empty) return;
    TrackTags song(
      String item,
      String artist,
      String title,
      int number, {
      String? album,
    }) => TrackTags(
      SourceLocation.build(id, item),
      artist: artist,
      album: album ?? "$artist Record",
      title: title,
      trackNumber: number,
      rating: item == "c" ? 5 : null,
    );
    add([
      song("a", "Band", "Anthem", 1),
      song("b", "Band", "Ballad", 2),
      song("c", "Choir", "Chorale", 3),
      song("d", "Band", "Encore", 4, album: "Band Live"),
    ]);
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A server whose audiobooks are refused to this user.
class _BooklessServer extends _Server implements HasBooks {
  _BooklessServer(super.id);

  @override
  Future<void> loadBooks(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async => throw const RemoteAuthException("403");
}

/// A phone that may not read its Music library.
class _DeniedBridge extends _Bridge {
  @override
  Future<bool> musicAccess() async => false;
}

const _phone = Size(390, 700);
const _tablet = Size(1000, 700);

void main() {
  final l10n = lookupRemoteSourcesLocalizations(const Locale("en"));
  final libraryText = lookupLibraryBrowserLocalizations(const Locale("en"));
  late MobileShell shell;
  late LibrarySourceManager sources;
  late AppLocalizations text;
  late String home;
  late String other;

  setUp(() async {
    if (Injector.instance.isRegistered<KeyValueStore>()) {
      await Injector.instance.unregister<KeyValueStore>();
    }
    Injector.instance.registerSingleton<KeyValueStore>(MemoryKeyValueStore());
    settings = MemoryKeyValueStore();
    _Server.loads = 0;
    text = await AppLocalizations.delegate.load(const Locale("en"));
    sources = LibrarySourceManager(
      store: settings,
      local: MediaLibrary(),
      credentials: _Credentials(),
      remoteFactory: (config, password) =>
          config.type == RemoteSourceType.audiobookshelf
          ? _BooklessServer(config.id)
          : _Server(config.id),
    );
    Future<String> add(String name) async => (await sources.addNavidrome(
      name: name,
      server: "http://${name.toLowerCase()}.example",
      user: "u",
      password: "p",
    )).id;
    home = await add("Home");
    other = await add("Away");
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
      skins: _Skins(
        ClassicSkin(const SkinInfo(name: "Base"), await loadBaseSkin()),
      ),
      localizations: text,
      persistence: scratchPersistence(phonePlayer),
    );
    await sources.open(home);
  });

  /// The view in a box of [size], as another window would embed it: in no
  /// page of its own.
  Future<void> pump(WidgetTester tester, {Size size = _phone}) async {
    // The screen is as wide as the box, so a wide one is a wide device.
    tester.view.physicalSize = Size(size.width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        scaffoldMessengerKey: shell.messengerKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // The screen it is part of has the Scaffold, for its messages.
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(
              size: size,
              child: MobileLibraryView(shell: shell),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder key(String value) => find.byKey(ValueKey(value));

  /// A source's row in the list the button naming the one picked opens.
  Finder chip(String source) => key("source:$source");

  /// A track's row. The details under the table, laid out even when folded,
  /// say the title of the one selected again.
  Finder track(String title) => find.text(title).first;

  /// The "⋯" at the end of the row of [title]: the one level with it.
  Finder more(WidgetTester tester, String title) {
    final at = tester.getCenter(track(title)).dy;
    final buttons = find.byIcon(Icons.more_horiz);
    final distances = [
      for (var i = 0; i < buttons.evaluate().length; i++)
        (tester.getCenter(buttons.at(i)).dy - at).abs(),
    ];
    return buttons.at(distances.indexOf(distances.reduce(math.min)));
  }

  List<String> queued() => [
    for (final entry in shell.player.playlist.entries)
      SourceLocation.parse(entry.location)!.itemId,
  ];

  String trackPath(String item) => SourceLocation.build(home, item);

  /// Past the wait in which a second tap is a double tap.
  Future<void> wait(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    // The tabs run past the edge of a narrow screen, which scrolls them.
    final tabs = find.byType(ReorderableList);
    // A tab scrolled far enough off isn't found until it is swiped back.
    if (finder.evaluate().isEmpty) {
      final scrollable = find.descendant(
        of: tabs,
        matching: find.byType(Scrollable),
      );
      tester.state<ScrollableState>(scrollable).position.jumpTo(0);
      await tester.pump();
      await tester.scrollUntilVisible(finder, 100, scrollable: scrollable);
    }
    await tester.ensureVisible(finder);
    // A list's items move when it is laid out again.
    if (find.ancestor(of: finder, matching: tabs).evaluate().isNotEmpty) {
      await tester.pump();
    }
    await tester.tap(finder);
    await wait(tester);
  }

  /// Opens the list of the open tab's sources.
  Future<void> openSources(WidgetTester tester) async {
    // One source is named, with nothing to open.
    if (key("source-picker").evaluate().isEmpty) return;
    await tester.tap(key("source-picker"));
    await tester.pumpAndSettle();
  }

  Future<void> closeSources(WidgetTester tester) async {
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, String source) async {
    await openSources(tester);
    await tap(tester, chip(source));
  }

  /// Opens a source's menu from its row in the list.
  Future<void> menuOf(WidgetTester tester, String source) async {
    await openSources(tester);
    await tap(tester, key("source-more:$source"));
  }

  String searchText(WidgetTester tester) =>
      tester.widget<EditableText>(find.byType(EditableText)).controller.text;

  /// Taps a button that adds to the playlist, which reads tags off the
  /// test's clock.
  Future<void> enqueue(WidgetTester tester) async {
    // A row of buttons scrolls sideways where they do not fit.
    await tester.ensureVisible(key("library-enqueue"));
    await tester.pump();
    await tester.tap(key("library-enqueue"));
    await tester.runAsync(pumpEventQueue);
    await wait(tester);
  }

  testWidgets("on a phone the sources are in a line above the library", (
    tester,
  ) async {
    await pump(tester);
    await openSources(tester);
    expect(chip(home), findsOneWidget);
    expect(chip(other), findsOneWidget);
    await closeSources(tester);
    expect(
      tester.getBottomLeft(key("source-picker")).dy,
      lessThan(tester.getTopLeft(track("Anthem")).dy),
    );
    // The artists are a page beside the tracks, which it opens on. The tracks
    // have no headings on a phone: each is a row of two lines.
    expect(key("library-page-browse"), findsOneWidget);
    expect(key("library-page-tracks"), findsOneWidget);
    expect(find.text(libraryText.mlColumnTitle), findsNothing);
    expect(find.textContaining("Band"), findsWidgets);
  });

  testWidgets("a tablet has the phone's layout too", (tester) async {
    await pump(tester, size: _tablet);
    await openSources(tester);
    expect(chip(home), findsOneWidget);
    expect(chip(other), findsOneWidget);
    await closeSources(tester);
    expect(key("library-view"), findsOneWidget);
    expect(find.text(libraryText.mlColumnTitle), findsNothing);
  });

  testWidgets("a box of any size has the same layout", (tester) async {
    for (final size in const [_tablet, _phone, _tablet, _phone]) {
      await pump(tester, size: size);
      expect(key("source-picker"), findsOneWidget, reason: "$size");
      expect(key("library-view"), findsOneWidget, reason: "$size");
      expect(track("Anthem"), findsOneWidget, reason: "$size");
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets("every layout fits a box as small as a phone's window", (
    tester,
  ) async {
    for (final size in const [Size(320, 330), Size(390, 330), _tablet]) {
      await pump(tester, size: size);
      for (final layout in ["browser", "split", "covers", "tracks"]) {
        await tap(tester, key("library-view"));
        await tap(tester, key("view-layout:$layout"));
        expect(tester.takeException(), isNull, reason: "$layout at $size");
      }
      await tap(tester, key("library-select"));
      expect(tester.takeException(), isNull, reason: "selecting at $size");
      await tap(tester, key("library-select"));
    }
  });

  testWidgets("the View sheet names the layouts and the sorts", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, key("library-view"));
    expect(find.text(libraryText.mlTouchViewLayout), findsOneWidget);
    expect(find.text(libraryText.mlLayoutTracks), findsOneWidget);
    expect(find.text(libraryText.mlLayoutBrowser), findsOneWidget);
    expect(find.text(libraryText.mlTouchViewSort), findsOneWidget);
    expect(key("view-sort:${libraryText.mlColumnRating}"), findsOneWidget);
    expect(key("view-refresh"), findsNothing);
  });

  testWidgets("a search survives the window changing size", (tester) async {
    await pump(tester, size: _tablet);
    await tester.enterText(find.byType(EditableText), "ballad");
    await wait(tester);
    await pump(tester);
    expect(searchText(tester), "ballad");
    expect(find.text("Anthem"), findsNothing);
    await pump(tester, size: _tablet);
    expect(searchText(tester), "ballad");
    expect(find.text("Anthem"), findsNothing);
  });

  testWidgets("picking another source loads it", (tester) async {
    await pump(tester);
    expect(_Server.loads, 1);
    await pick(tester, other);
    expect(_Server.loads, 2);
    expect(track("Anthem"), findsOneWidget);
  });

  testWidgets("the Radio tab pins the favorites over the directory, and "
      "plays one of them", (tester) async {
    await Injector.instance<KeyValueStore>().setStringList(
      "amped.radio_favorites",
      [
        '{"id":"x:7","name":"Kept FM","streamUrl":"http://radio.test/kept"}',
      ],
    );
    await pump(tester);
    await tap(tester, key("section:$radioSectionId"));
    // One page, with nothing to drop down: the favorites are pinned in it.
    expect(key("source-picker"), findsNothing);
    expect(key("source-name"), findsNothing);
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    expect(find.byIcon(Icons.trending_up), findsOneWidget);
    await tap(tester, find.text("Favorites"));
    expect(find.text("Kept FM"), findsOneWidget);
    await tester.longPress(find.text("Kept FM"));
    await tester.pumpAndSettle();
    await tap(tester, find.text("Add to playlist"));
    expect(
      [for (final entry in shell.player.playlist.entries) entry.location],
      contains("http://radio.test/kept"),
    );
  });

  testWidgets("a tab shows its own sources below the tabs", (tester) async {
    await pump(tester);
    final stats = chip("${statisticsSourcePrefix}mostPlayed");
    expect(stats, findsNothing);
    await tap(tester, key("section:$statisticsSectionId"));
    expect(
      tester.getBottomLeft(key("section:$statisticsSectionId")).dy,
      lessThan(tester.getTopLeft(key("source-picker")).dy),
    );
    await openSources(tester);
    expect(stats, findsOneWidget);
    expect(chip(home), findsNothing);
  });

  testWidgets("a tab goes back to the source last picked in it", (
    tester,
  ) async {
    await pump(tester);
    await pick(tester, other);
    await tap(tester, key("section:$statisticsSectionId"));
    await tap(tester, key("section:remote"));
    expect(
      shell.libraryViewSettings?.sourceId,
      other,
    );
  });

  testWidgets("a tab with nothing to pick shows nothing of the one before", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, key("section:$playlistsSectionId"));
    expect(key("action:${libraryText.mlNewPlaylistRow}"), findsOneWidget);
    expect(key("source-picker"), findsNothing);
    // Not the tracks of the Remote tab, which it was opened from.
    expect(find.text("Anthem"), findsNothing);
    expect(key("library-empty-section"), findsOneWidget);
    // Back to a tab with sources: the library is there as it was.
    await tap(tester, key("section:remote"));
    expect(key("source-picker"), findsOneWidget);
    expect(track("Anthem"), findsOneWidget);
    expect(key("library-empty-section"), findsNothing);
  });

  testWidgets("an empty Music library says where its songs come from", (
    tester,
  ) async {
    final bridge = _Bridge();
    MobileServices.register(player: shell.player, sources: sources);
    shell = MobileShell(
      player: shell.player,
      skins: shell.skins,
      localizations: text,
      persistence: scratchPersistence(shell.player),
      music: MusicAppLibrary(bridge, exportFolder: () async => "/tmp"),
      bridge: bridge,
    );
    await pump(tester);
    await tap(tester, key("section:$deviceSectionId"));
    expect(find.text(text.mobileMusicLibraryEmpty), findsOneWidget);
    expect(find.text(libraryText.mlEmpty), findsNothing);
  });

  testWidgets("the chip that asks for the Music library is read in full", (
    tester,
  ) async {
    final bridge = _DeniedBridge();
    MobileServices.register(player: shell.player, sources: sources);
    shell = MobileShell(
      player: shell.player,
      skins: shell.skins,
      localizations: text,
      persistence: scratchPersistence(shell.player),
      music: MusicAppLibrary(bridge, exportFolder: () async => "/tmp"),
      bridge: bridge,
    );
    await pump(tester, size: const Size(320, 700));
    await tap(tester, key("section:$deviceSectionId"));
    final label = find.text(text.mobileAllowMusic);
    expect(label, findsOneWidget);
    expect(
      tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
      isFalse,
    );
    // Whole, not cut with an ellipsis.
    expect(tester.getSize(label).width, greaterThan(100));
  });

  testWidgets("an empty server doesn't offer to add folders", (tester) async {
    _Server.empty = true;
    addTearDown(() => _Server.empty = false);
    await pump(tester);
    await pick(tester, other);
    expect(find.text(libraryText.mlSourceEmpty), findsOneWidget);
    expect(find.text(libraryText.mlEmpty), findsNothing);
  });

  testWidgets("Add source ends the servers, and opens their kinds", (
    tester,
  ) async {
    await pump(tester);
    final add = key("action:${text.mobileAddSourceRow}");
    expect(
      tester.getTopLeft(add).dx,
      greaterThan(tester.getTopRight(key("source-picker")).dx - 1),
    );
    await tester.ensureVisible(add);
    await tap(tester, add);
    expect(find.text(l10n.libraryChooseSourceType), findsOneWidget);
    expect(key("source:$home"), findsNothing);
  });

  testWidgets("the kinds and the form have one back button, the page's", (
    tester,
  ) async {
    await pump(tester);
    final inHeader = find.descendant(
      of: find.byType(PreferencesSubpageHeader),
      matching: find.byType(IconButton),
    );
    final add = key("action:${text.mobileAddSourceRow}");
    await tester.ensureVisible(add);
    await tap(tester, add);
    expect(find.text(l10n.libraryChooseSourceType), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    expect(inHeader, findsNothing);
    // On to a form, which has no arrow either; back goes to the kinds first.
    await tap(tester, find.text("Jellyfin").first);
    expect(inHeader, findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(find.text(l10n.libraryChooseSourceType), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(find.text(l10n.libraryChooseSourceType), findsNothing);
  });

  testWidgets("with no server, the Remote tab still adds one", (tester) async {
    await sources.remove(home);
    await sources.remove(other);
    await tester.runAsync(
      () => shell.savedPlaylists.create("Mine", const []),
    );
    await pump(tester);
    await tap(tester, key("section:$remoteSectionId"));
    expect(key("action:${text.mobileAddSourceRow}"), findsOneWidget);
  });

  testWidgets("a long press on a server edits it", (tester) async {
    await pump(tester);
    await menuOf(tester, other);
    await wait(tester);
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text("Away"),
      ),
      findsOneWidget,
    );
    expect(find.text(text.mlMenuRefreshSource), findsOneWidget);
    await tap(tester, find.text(text.libraryEditSource));
    expect(find.widgetWithText(TextField, "Away"), findsOneWidget);
  });

  testWidgets("Refresh asks to sign in only where that is missing", (
    tester,
  ) async {
    final id = (await sources.addAudiobookshelf(
      name: "Shelf",
      server: "http://shelf.example",
      token: "t",
    )).id;
    await sources.open(id);
    await sources.openBooks(id);
    await pump(tester);
    Future<void> refresh(String source) async {
      await menuOf(tester, source);
      await wait(tester);
      await tap(tester, find.text(text.mlMenuRefreshSource));
    }

    // The podcasts are fine: they are read again.
    await tap(tester, key("section:podcasts"));
    _Server.loads = 0;
    await refresh(id);
    expect(_Server.loads, 1);
    expect(find.widgetWithText(TextField, "Shelf"), findsNothing);

    await tap(tester, key("section:$audiobooksSectionId"));
    await refresh("$bookSourcePrefix$id");
    expect(find.widgetWithText(TextField, "Shelf"), findsOneWidget);
  });

  testWidgets("a long press removes a server, once confirmed", (
    tester,
  ) async {
    await pump(tester);
    Future<void> remove() async {
      await menuOf(tester, other);
      await wait(tester);
      await tap(tester, find.text(text.libraryRemoveSource));
      expect(
        find.text(l10n.libraryRemoveConfirm("Away")),
        findsOneWidget,
      );
    }

    await remove();
    await tap(tester, find.text(text.cancel));
    await openSources(tester);
    expect(chip(other), findsOneWidget);
    await closeSources(tester);
    await remove();
    await tap(tester, key("source-remove-confirm"));
    await openSources(tester);
    expect(chip(other), findsNothing);
    expect(sources.remotes.map((server) => server.id), [home]);
  });

  testWidgets("in the tablet's tree too, a long press has the menu", (
    tester,
  ) async {
    await pump(tester, size: _tablet);
    await openSources(tester);
    await tester.longPress(chip(other));
    await wait(tester);
    expect(find.text(text.libraryEditSource), findsOneWidget);
    expect(find.text(text.libraryRemoveSource), findsOneWidget);
  });

  testWidgets("on Android, Add folder ends the Library tab", (tester) async {
    final bridge = _Bridge();
    MobileServices.register(player: shell.player, sources: sources);
    shell = MobileShell(
      player: shell.player,
      skins: shell.skins,
      localizations: text,
      persistence: scratchPersistence(shell.player),
      music: FolderMusic(bridge, store: settings),
      bridge: bridge,
    );
    await pump(tester);
    await tap(tester, key("section:$deviceSectionId"));
    expect(key("action:${text.mobileAddFolderRow}"), findsOneWidget);
  });

  testWidgets("iOS offers no folders for its library", (tester) async {
    final bridge = _Bridge();
    MobileServices.register(player: shell.player, sources: sources);
    shell = MobileShell(
      player: shell.player,
      skins: shell.skins,
      localizations: text,
      persistence: scratchPersistence(shell.player),
      music: MusicAppLibrary(bridge, exportFolder: () async => "/tmp"),
      bridge: bridge,
    );
    await pump(tester);
    await tap(tester, key("section:$deviceSectionId"));
    expect(key("action:${text.mobileAddFolderRow}"), findsNothing);
  });

  testWidgets("Preferences manages the device's and servers' sources", (
    tester,
  ) async {
    final bridge = _Bridge();
    MobileServices.register(player: shell.player, sources: sources);
    shell = MobileShell(
      player: shell.player,
      skins: shell.skins,
      localizations: text,
      persistence: scratchPersistence(shell.player),
      music: MusicAppLibrary(bridge, exportFolder: () async => "/tmp"),
      bridge: bridge,
    );
    await tester.runAsync(shell.music!.load);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MobilePreferencesPage(shell: shell),
      ),
    );
    await tester.pumpAndSettle();
    // The Media Library section is below the fold: the section header's menu
    // jumps to it, and its action opens the sources page the navigator pushes.
    await tap(
      tester,
      find.byType(PlatformPopupMenuButton<PreferencesPage>).first,
    );
    await tap(
      tester,
      find.widgetWithText(
        PlatformPopupMenuItem<PreferencesPage>,
        libraryText.mediaLibraryPreferences,
      ),
    );
    await tap(tester, find.text(text.mobileManageSources));
    expect(find.text(text.mobileMusicLibrary), findsOneWidget);
    expect(find.text("Home"), findsOneWidget);
    expect(find.text("Away"), findsOneWidget);
    expect(find.text(l10n.libraryAddSource), findsOneWidget);
  });

  testWidgets("a long press removes a folder, once confirmed", (
    tester,
  ) async {
    final bridge = _Bridge();
    final music = FolderMusic(bridge, store: settings);
    final folder = Directory.systemTemp.createTempSync("EmptyFolder");
    addTearDown(() => folder.deleteSync(recursive: true));
    final song = File("${folder.path}/notes.txt")..writeAsStringSync("x");
    MobileServices.register(player: shell.player, sources: sources);
    shell = MobileShell(
      player: shell.player,
      skins: shell.skins,
      localizations: text,
      persistence: scratchPersistence(shell.player),
      music: music,
      bridge: bridge,
    );
    await tester.runAsync(() => music.add(folder.path));
    await pump(tester);
    final source = "$folderSourcePrefix${folder.path}";
    await tap(tester, key("section:$deviceSectionId"));
    expect(find.text(text.mobileNoMusicInFolder), findsOneWidget);

    final question = text.mobileRemoveFolderConfirm(folderName(folder.path));
    Future<void> remove() async {
      await menuOf(tester, source);
      await wait(tester);
      // A folder has nothing to edit.
      expect(find.text(text.libraryEditSource), findsNothing);
      await tap(tester, find.text(text.libraryRemoveSource));
      expect(find.text(question), findsOneWidget);
    }

    await remove();
    await tap(tester, find.text(text.cancel));
    expect(music.folders, [folder.path]);
    await remove();
    await tester.tap(key("source-remove-confirm"));
    await tester.runAsync(pumpEventQueue);
    await wait(tester);
    expect(music.folders, isEmpty);
    // The library refreshes off the removal's own events, which a slow
    // machine can deliver after the first pump.
    final gone = find.text(folderName(folder.path));
    for (var i = 0; i < 5 && gone.evaluate().isNotEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await wait(tester);
    }
    expect(gone, findsNothing);
    expect(song.existsSync(), isTrue);
  });

  testWidgets("a folder of videos is listed under Videos on Android", (
    tester,
  ) async {
    final bridge = _Bridge();
    final music = FolderMusic(bridge, store: settings);
    final folder = Directory.systemTemp.createTempSync("VideoFolder");
    addTearDown(() => folder.deleteSync(recursive: true));
    File("${folder.path}/clip.mp4").writeAsStringSync("x");
    MobileServices.register(player: shell.player, sources: sources);
    shell = MobileShell(
      player: shell.player,
      skins: shell.skins,
      localizations: text,
      persistence: scratchPersistence(shell.player),
      music: music,
      bridge: bridge,
    );
    await tester.runAsync(
      () => music.add(folder.path, kind: FolderKind.videos),
    );

    final sections = mobileSections(shell);
    final section = sections.singleWhere(
      (s) => s.id == videosSectionId,
    );
    expect(section.sources, hasLength(1));
    final source = section.sources.single;
    // Its own id, told apart from the folder's music source.
    expect(source.id, "$videoFolderSourcePrefix${folder.path}");
    expect(source.label, folderName(folder.path));
    expect(source.icon, folderKindIcon(FolderKind.videos));
    expect(source.plainVideos, isTrue);
    expect(source.movies, isFalse);
    expect(source.shows, isFalse);
    expect(source.library!.tracks.single.path, "${folder.path}/clip.mp4");
    // Android adds folders of videos through the kind dialog, so the section
    // has no row of its own.
    expect(section.actions, isEmpty);
    // A folder of videos takes no audio, so no section lists it as music;
    // a mixed folder is in both (see below).
    expect(
      mobileSources(shell).map((s) => s.id),
      isNot(contains("$folderSourcePrefix${folder.path}")),
    );
  });

  testWidgets("a mixed folder is in the device and the Videos sections", (
    tester,
  ) async {
    final bridge = _Bridge();
    final music = FolderMusic(bridge, store: settings);
    final folder = Directory.systemTemp.createTempSync("MixedFolder");
    addTearDown(() => folder.deleteSync(recursive: true));
    MobileServices.register(player: shell.player, sources: sources);
    shell = MobileShell(
      player: shell.player,
      skins: shell.skins,
      localizations: text,
      persistence: scratchPersistence(shell.player),
      music: music,
      bridge: bridge,
    );
    await tester.runAsync(() => music.add(folder.path));

    final sections = mobileSections(shell);
    final device = sections.singleWhere((s) => s.id == deviceSectionId);
    expect(
      device.sources.map((s) => s.id),
      contains("$folderSourcePrefix${folder.path}"),
    );
    final videos = sections.singleWhere((s) => s.id == videosSectionId);
    expect(
      videos.sources.map((s) => s.id),
      contains("$videoFolderSourcePrefix${folder.path}"),
    );
  });

  testWidgets("a folder of music is not listed under Videos", (tester) async {
    final bridge = _Bridge();
    final music = FolderMusic(bridge, store: settings);
    final folder = Directory.systemTemp.createTempSync("MusicFolder");
    addTearDown(() => folder.deleteSync(recursive: true));
    MobileServices.register(player: shell.player, sources: sources);
    shell = MobileShell(
      player: shell.player,
      skins: shell.skins,
      localizations: text,
      persistence: scratchPersistence(shell.player),
      music: music,
      bridge: bridge,
    );
    await tester.runAsync(
      () => music.add(folder.path, kind: FolderKind.music),
    );

    final sections = mobileSections(shell);
    // Nothing takes videos: no Videos section at all.
    expect(sections.where((s) => s.id == videosSectionId), isEmpty);
  });

  testWidgets("on a wide screen the pages keep to a readable width", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> show(Widget page) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MobileWidthLimits(child: child!),
          home: page,
        ),
      );
      await tester.pumpAndSettle();
    }

    void expectNarrow(Finder finder) {
      expect(finder, findsWidgets);
      for (var i = 0; i < finder.evaluate().length; i++) {
        final rect = tester.getRect(finder.at(i));
        expect(rect.width, lessThanOrEqualTo(maxContentWidth));
        expect(rect.center.dx, closeTo(600, 1));
      }
    }

    await show(MobileSourcesPage(key: UniqueKey(), shell: shell));
    expectNarrow(find.byType(SourcePanel));
    await show(MobileSourcesPage(key: UniqueKey(), shell: shell, adding: true));
    expectNarrow(find.byType(SourceTypePicker));
    await show(
      MobileSourcesPage(
        key: UniqueKey(),
        shell: shell,
        editing: sources.remotes.first,
      ),
    );
    expectNarrow(find.byType(PlatformFormBox));
    // A long dialog keeps to a readable width, however long its content.
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(PlatformAppBar).first),
        builder: (_) => AlertDialog(content: Text("long " * 200)),
      ),
    );
    await tester.pumpAndSettle();
    final dialog = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(Material),
    );
    expect(
      tester.getSize(dialog.first).width,
      lessThanOrEqualTo(MobileWidthLimits.maxDialogWidth),
    );
  });

  testWidgets("by touch the bottom row has no button to add with", (
    tester,
  ) async {
    for (final size in const [_phone, _tablet]) {
      await pump(tester, size: size);
      expect(find.text("+"), findsNothing);
      expect(key("library-play"), findsOneWidget);
    }
  });

  testWidgets("a server's source wears its logo", (tester) async {
    await pump(tester);
    expect(
      tester
          .widget<SourceTypeLogo>(
            find.descendant(
              of: key("source-picker"),
              matching: find.byType(SourceTypeLogo),
            ),
          )
          .type,
      RemoteSourceType.navidrome,
    );
  });

  testWidgets("a tap selects one track, and Enqueue takes it", (tester) async {
    await pump(tester);
    await tap(tester, track("Anthem"));
    await tap(tester, track("Ballad"));
    await enqueue(tester);
    expect(queued(), ["b"]);
  });

  testWidgets("a phone's rows say the artist and album under the title", (
    tester,
  ) async {
    await pump(tester);
    expect(find.text("Band · Band Record"), findsWidgets);
    await pump(tester, size: _tablet);
    expect(find.text("Band · Band Record"), findsWidgets);
  });

  testWidgets("on a phone, selecting has boxes, a count and Done", (
    tester,
  ) async {
    await pump(tester);
    expect(key("check:${trackPath("a")}"), findsNothing);
    await tap(tester, key("library-select"));
    expect(find.text(libraryText.mlTouchSelectedCount(0)), findsOneWidget);
    expect(key("check:${trackPath("a")}"), findsOneWidget);
    await tap(tester, track("Anthem"));
    await tap(tester, track("Chorale"));
    expect(find.text(libraryText.mlTouchSelectedCount(2)), findsOneWidget);
    await tap(tester, find.text(libraryText.mlTouchDone));
    expect(key("check:${trackPath("a")}"), findsNothing);
    expect(find.text(libraryText.mlTouchSelect), findsOneWidget);
  });

  testWidgets("while selecting, taps pick several", (tester) async {
    await pump(tester);
    await tap(tester, key("library-select"));
    await tap(tester, track("Anthem"));
    await tap(tester, track("Chorale"));
    await enqueue(tester);
    expect(queued(), ["a", "c"]);
  });

  testWidgets("All selects every track listed", (tester) async {
    await pump(tester);
    expect(key("library-select-all"), findsNothing);
    await tap(tester, key("library-select"));
    await tap(tester, key("library-select-all"));
    await enqueue(tester);
    expect(queued(), ["d", "a", "b", "c"]);
  });

  testWidgets("All becomes None once every track is selected", (tester) async {
    await pump(tester);
    // The "All" source has the button's word too.
    Finder inButton(String label) => find.descendant(
      of: key("library-select-all"),
      matching: find.text(label),
    );
    await tap(tester, key("library-select"));
    expect(inButton(libraryText.mlTouchAll), findsOneWidget);
    await tap(tester, key("library-select-all"));
    expect(inButton(libraryText.mlTouchNone), findsOneWidget);
    expect(inButton(libraryText.mlTouchAll), findsNothing);
    await tap(tester, key("library-select-all"));
    expect(find.text(libraryText.mlTouchSelectedCount(0)), findsOneWidget);
    expect(inButton(libraryText.mlTouchAll), findsOneWidget);
  });

  testWidgets("while selecting, a long press selects up to there", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, key("library-select"));
    await tap(tester, track("Anthem"));
    await tester.longPress(track("Chorale"));
    await wait(tester);
    // No menu: the long press selected.
    expect(find.text(text.mlMenuPlay(3)), findsNothing);
    await enqueue(tester);
    expect(queued(), ["a", "b", "c"]);
  });

  testWidgets("a double tap plays the track alone", (tester) async {
    await pump(tester);
    await tester.tap(track("Ballad"));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(track("Ballad"));
    await tester.runAsync(pumpEventQueue);
    await wait(tester);
    expect(queued(), ["b"]);
  });

  testWidgets("two slow taps play nothing", (tester) async {
    await pump(tester);
    await tap(tester, track("Ballad"));
    await tap(tester, track("Ballad"));
    await tester.runAsync(pumpEventQueue);
    expect(queued(), isEmpty);
  });

  testWidgets("a track's ⋯ opens its menu", (tester) async {
    await pump(tester);
    await tester.tap(more(tester, "Anthem"));
    await wait(tester);
    expect(find.text(text.mlMenuPlay(1)), findsOneWidget);
    expect(find.text(text.mlMenuAddToPlaylist), findsOneWidget);
    // It says what it is of.
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text("Anthem"),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(text.mlMenuEnqueue(1)));
    await tester.runAsync(pumpEventQueue);
    await wait(tester);
    expect(queued(), ["a"]);
  });

  testWidgets("an artist picked in the panes narrows the tracks", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, key("library-page-browse"));
    await tap(tester, find.text("Choir").first);
    expect(find.text("Anthem"), findsNothing);
    expect(track("Chorale"), findsOneWidget);
    // It went back to the tracks, and the header says what is picked.
    expect(
      tester.getTopLeft(track("Chorale")).dx,
      lessThan(_phone.width),
    );
    expect(
      find.descendant(
        of: key("library-page-browse"),
        matching: find.text("Choir"),
      ),
      findsOneWidget,
    );
  });

  testWidgets("the artists page is a swipe away, and the header turns it", (
    tester,
  ) async {
    await pump(tester);
    // The browse list is off to the left, out of reach and not hit.
    expect(tester.getTopLeft(track("Anthem")).dx, lessThan(_phone.width));
    await tester.drag(track("Anthem"), const Offset(300, 0));
    await wait(tester);
    expect(find.text(libraryText.mlAllArtists), findsWidgets);
    expect(
      tester.getTopLeft(find.text("Choir").first).dx,
      lessThan(_phone.width),
    );
    await tap(tester, key("library-page-tracks"));
    expect(track("Anthem").hitTestable(), findsOneWidget);
  });

  testWidgets("covers are pages too: an artist, then an album, then tracks", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, key("library-view"));
    await tap(tester, key("view-layout:covers"));
    expect(key("library-page-browse"), findsOneWidget);
    expect(key("library-page-1"), findsOneWidget);
    expect(key("library-page-tracks"), findsOneWidget);
    await tap(tester, key("library-page-browse"));
    await tap(tester, find.text("Choir").first);
    // Choir has one album: no page of albums to pick it from, so on to the
    // tracks.
    expect(key("library-page-1"), findsNothing);
    expect(track("Chorale"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    "the default drills down: an artist, then an album, then tracks",
    (
      tester,
    ) async {
      await pump(tester);
      expect(key("library-page-browse"), findsOneWidget);
      await tap(tester, key("library-page-browse"));
      await tap(tester, find.text("Band").first);
      // Band has two albums: on to the albums, not to every track of Band.
      expect(find.text("Band Live"), findsOneWidget);
      expect(find.text("Chorale"), findsNothing);
      await tap(tester, find.text("Band Live"));
      expect(track("Encore"), findsOneWidget);
      expect(find.text("Anthem"), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets("an artist with one album goes straight to the tracks", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, key("library-page-browse"));
    await tap(tester, find.text("Choir").first);
    expect(track("Chorale"), findsOneWidget);
    expect(find.text("Choir Record"), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets("a tablet keeps the artists beside the tracks", (tester) async {
    await pump(tester, size: _tablet);
    expect(key("library-page-browse"), findsNothing);
    expect(find.text(libraryText.mlAllArtists), findsOneWidget);
    expect(track("Anthem"), findsOneWidget);
  });

  testWidgets("the search box narrows the tracks, and empties", (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byType(EditableText), "ballad");
    await wait(tester);
    expect(track("Ballad"), findsOneWidget);
    expect(find.text("Anthem"), findsNothing);
    await tap(tester, key("library-search-clear"));
    expect(track("Anthem"), findsOneWidget);
  });

  testWidgets("Sort offers the columns and sorts by the one picked", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, key("library-view"));
    await tap(tester, key("view-sort:${libraryText.mlColumnRating}"));
    expect(
      tester.getTopLeft(track("Chorale")).dy,
      lessThan(tester.getTopLeft(track("Anthem")).dy),
    );
    expect(shell.libraryViewSettings?.musicSortColumn, LibraryColumn.rating);
  });

  testWidgets("tapping the sort in use reverses it", (tester) async {
    await pump(tester);
    await tap(tester, key("library-view"));
    await tap(tester, key("view-sort:${libraryText.mlColumnRating}"));
    expect(shell.libraryViewSettings?.musicSortAscending, isFalse);
    await tap(tester, key("library-view"));
    await tap(tester, key("view-sort:${libraryText.mlColumnRating}"));
    expect(shell.libraryViewSettings?.musicSortAscending, isTrue);
    // The sheet stays open, with the arrow turned round.
    expect(key("view-sort:${libraryText.mlColumnRating}"), findsOneWidget);
  });

  testWidgets("pulling the list down reads the source anew", (tester) async {
    await pump(tester);
    expect(_Server.loads, 1);
    await tester.drag(track("Anthem"), const Offset(0, 400));
    await wait(tester);
    expect(_Server.loads, 2);
  });

  testWidgets("the source and layout are kept for the next time", (
    tester,
  ) async {
    await pump(tester);
    await pick(tester, other);
    MobileServices.register(player: shell.player, sources: sources);
    final next = MobileShell(
      player: shell.player,
      skins: shell.skins,
      localizations: text,
      persistence: scratchPersistence(shell.player),
    );
    await tester.runAsync(next.readLibraryViewSettings);
    expect(next.libraryViewSettings?.sourceId, other);
  });

  testWidgets("on a phone the details open in a sheet, not under the list", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, track("Anthem"));
    expect(key("library-details"), findsOneWidget);
    // Only the bar: the details themselves are not laid out under the list.
    expect(key("library-details-close"), findsNothing);
    await tap(tester, key("library-details"));
    expect(key("library-details-heading"), findsOneWidget);
    // The sheet is as tall as what it holds, not most of the screen.
    expect(
      tester.getSize(find.byType(BottomSheet)).height,
      lessThan(tester.view.physicalSize.height * 0.5),
    );
    // Tapping the whole heading closes the sheet.
    await tap(tester, key("library-details-heading"));
    expect(key("library-details-heading"), findsNothing);

    await tap(tester, key("library-details"));
    await tester.drag(key("library-details-heading"), const Offset(0, 40));
    await wait(tester);
    // Dragging the heading down closes it like a drawer.
    expect(key("library-details-heading"), findsNothing);
    expect(key("library-details-close"), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets("a phone first shows the title, with the details folded", (
    tester,
  ) async {
    await pump(tester);
    await pick(tester, other);
    expect(shell.libraryViewSettings?.musicColumns.first, LibraryColumn.title);
    expect(shell.libraryViewSettings?.coverCollapsed, isTrue);
  });

  testWidgets("a source that appears late is gone back to", (tester) async {
    shell.saveLibraryViewSettings(
      const LibraryViewSettings(sourceId: "later", artists: {"Choir"}),
    );
    await pump(tester);
    // The first source stands in.
    expect(track("Anthem"), findsOneWidget);
    final saved = shell.libraryViewSettings;
    expect(saved?.sourceId, "later");
  });

  testWidgets("a bookmark's note is edited, and emptied, from its menu", (
    tester,
  ) async {
    addTearDown(() => LibraryView.sourceRequest.value = null);
    await tester.runAsync(
      () => shell.bookmarkActions.addItems(["/x/one.mp3"]),
    );
    LibraryView.sourceRequest.value = bookmarkSourcePrefix;
    await pump(tester);
    await wait(tester);

    for (final note in ["Solo", ""]) {
      await tester.longPress(find.text("one"));
      await wait(tester);
      await tap(tester, find.text("Edit note..."));
      await tester.enterText(find.byType(TextField).last, note);
      await tap(tester, find.text(text.ok));
      await tester.runAsync(pumpEventQueue);
      await wait(tester);
      expect(shell.bookmarks.all.single.note, note);
    }
  });

  testWidgets("a saved playlist's tracks are removed from its menu", (
    tester,
  ) async {
    await tester.runAsync(
      () => shell.savedPlaylists.create("Mine", [
        const SavedPlaylistItem("/x/one.mp3", title: "One"),
        const SavedPlaylistItem("/x/two.mp3", title: "Two"),
      ]),
    );
    await pump(tester);
    // The playlist is picked as its tab opens, on the page of its tracks.
    await tap(tester, key("section:$playlistsSectionId"));
    await tester.tap(more(tester, "One"));
    await wait(tester);
    await tester.tap(find.text(text.mobileRemoveFromPlaylist));
    await wait(tester);
    expect(
      [
        for (final item in shell.savedPlaylists.playlists.single.items)
          item.title,
      ],
      ["Two"],
    );
  });

  testWidgets("tracks added to a saved playlist keep their titles", (
    tester,
  ) async {
    await tester.runAsync(
      () => shell.savedPlaylists.create("Mine", const []),
    );
    await pump(tester);
    await tester.tap(more(tester, "Anthem"));
    await wait(tester);
    await tap(tester, find.text(text.mlMenuAddToPlaylist));
    await tester.tap(find.widgetWithText(ListTile, "Mine"));
    await wait(tester);
    expect(
      shell.savedPlaylists.playlists.single.items.single.title,
      "Band - Anthem",
    );
  });

  testWidgets("the statistics are among the sources", (tester) async {
    await pump(tester);
    await tap(tester, key("section:$statisticsSectionId"));
    expect(find.text(libraryText.mlStatsMostPlayed), findsOneWidget);
  });

  testWidgets("with nothing to show it offers to add a source", (
    tester,
  ) async {
    await sources.remove(home);
    await sources.remove(other);
    await pump(tester);
    expect(find.text(text.mobileAddMediaSource), findsOneWidget);
  });

  testWidgets("the skin frames the view, and colors it", (tester) async {
    await pump(tester);
    expect(find.byType(LibraryWindow), findsOneWidget);
    final skin = shell.skin!;
    // Inside the frame, at the scale of the player's windows.
    final scale = MobileLibraryFrame.scaleFor(_phone.width);
    expect(scale, closeTo(390 / 275, 0.001));
    final library = tester.getRect(find.byType(LibraryView));
    expect(library.left, closeTo(embedWindowInsets.left * scale, 0.5));
    expect(library.top, greaterThan(embedWindowInsets.top * scale - 0.5));
    final view = tester.widget<LibraryView>(find.byType(LibraryView));
    expect(view.colors, skin.pledit);
    expect(view.skin, skin);
    expect(find.byType(SkinScrollbar), findsWidgets);
  });

  testWidgets("the frame's close button closes the window", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: shell.navigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MobilePlayerScreen(shell: shell),
      ),
    );
    shell.showLibrary();
    await tester.pumpAndSettle();
    await tester.tap(key("library-close"));
    await tester.pumpAndSettle();
    expect(find.byType(MobileLibraryView), findsNothing);
  });

  testWidgets("a long press on an album has a menu headed by the album", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, key("library-page-browse"));
    await tap(tester, find.text("Band").first);
    await tester.longPress(find.text("Band Record"));
    await wait(tester);
    expect(find.text(text.mlMenuPlay(2)), findsOneWidget);
    // The header names the album and its artist, in place of a count.
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text("Band Record"),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text("Band"),
      ),
      findsOneWidget,
    );
  });

  testWidgets("a long press on an artist names how many tracks it has", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, key("library-page-browse"));
    await tester.longPress(find.text("Band").first);
    await wait(tester);
    expect(find.text(text.mlMenuPlay(3)), findsOneWidget);
    expect(find.text(text.mlSelectedTrackCount(3)), findsOneWidget);
  });

  testWidgets("a saved playlist has its own menu and a place to add", (
    tester,
  ) async {
    await tester.runAsync(
      () => shell.savedPlaylists.create("Mine", [
        const SavedPlaylistItem("/x/one.mp3", title: "One"),
      ]),
    );
    await pump(tester);
    await tap(tester, key("section:$playlistsSectionId"));
    await tap(tester, find.text(libraryText.mlSectionPlaylists).last);
    await tester.longPress(find.text("Mine").last);
    await wait(tester);
    expect(find.text(text.mlMenuDuplicatePlaylist), findsOneWidget);
    await tester.tap(find.text(text.mlMenuDuplicatePlaylist));
    await tester.runAsync(pumpEventQueue);
    await wait(tester);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await wait(tester);
    expect(shell.savedPlaylists.playlists, hasLength(2));
  });

  testWidgets("the playlists page makes, saves and imports playlists", (
    tester,
  ) async {
    await tester.runAsync(
      () => shell.savedPlaylists.create("Mine", [
        const SavedPlaylistItem("/x/one.mp3", title: "One"),
      ]),
    );
    await pump(tester);
    await tap(tester, key("section:$playlistsSectionId"));
    await tap(tester, find.text(libraryText.mlSectionPlaylists).last);
    // New names the playlist in the list itself.
    await tap(tester, find.text("New"));
    await tester.enterText(find.byType(EditableText).last, "Fresh");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await wait(tester);
    expect(
      shell.savedPlaylists.playlists.map((p) => p.name),
      containsAll(["Mine", "Fresh"]),
    );
    // Import asks the system for a file, which a test cannot choose.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    // The action strip scrolls sideways where its buttons do not fit.
    await tester.ensureVisible(find.text("Import"));
    await tester.pump();
    await tester.tap(find.text("Import"));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(seconds: 10));
    expect(tester.takeException(), isNull);
  });

  testWidgets("a playlist's menu plays, enqueues and deletes it", (
    tester,
  ) async {
    await tester.runAsync(
      () => shell.savedPlaylists.create("Mine", [
        SavedPlaylistItem(trackPath("a"), title: "Anthem"),
      ]),
    );
    await pump(tester);
    await tap(tester, key("section:$playlistsSectionId"));
    await tap(tester, find.text(libraryText.mlSectionPlaylists).last);
    await tester.longPress(find.text("Mine").last);
    await wait(tester);
    await tester.tap(find.text(text.mlMenuEnqueue(2)));
    await tester.runAsync(pumpEventQueue);
    await wait(tester);
    expect(queued(), ["a"]);

    await tester.longPress(find.text("Mine").last);
    await wait(tester);
    await tester.tap(find.text(text.mlMenuDeletePlaylist));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await wait(tester);
    expect(shell.savedPlaylists.playlists, isEmpty);
    // Past the covers' retries.
    await tester.pump(const Duration(seconds: 20));
  });
}
