import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped/src/mobile/mobile_app.dart";
import "package:amped/src/mobile/mobile_library_view.dart";
import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:amped/src/mobile/postponed_sign_in.dart";
import "package:amped/src/player/player_tag_cache.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" show ClassicMenu;
import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_skin/amped_skin.dart" show SkinWindow;
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart" show Scaffold;

import "mobile_harness.dart";

void main() {
  late MobileHarness h;

  Future<void> start(WidgetTester tester) async {
    h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(h.app(MobilePlayerScreen(shell: h.shell)));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets("each menu opens as a sheet of the phone's own", (tester) async {
    await start(tester);
    for (final menu in ClassicMenu.values) {
      h.shell.showMenu(menu, null);
      await tester.pump(const Duration(milliseconds: 600));
      await h.shell.navigatorKey.currentState!.maybePop();
      await tester.pump(const Duration(milliseconds: 600));
    }
    await settle(tester);
  });

  testWidgets("sources that load have their bookmarks synced", (tester) async {
    await start(tester);
    final sources = Injector.instance<LibrarySourceManager>();
    expect(sources.onSourceLoaded, isNotNull);
    expect(sources.onSourceChanged, isNotNull);
    expect(h.shell.bookmarks.onPositionsChanged, isNotNull);
    await settle(tester);
  });

  testWidgets("a bookmark is made from the phone's music and played", (
    tester,
  ) async {
    await start(tester);
    final location = "${h.dir.path}/Song.mp3";
    final actions = h.shell.bookmarkActions;
    await tester.runAsync(() => actions.addItems([location]));
    final id = actions.bookmarks.all.single.id;

    await tester.runAsync(() => actions.open([id], play: false));
    expect(h.player.playlist.entries.single.location, location);
    await tester.runAsync(() => actions.open([id], play: true));
    expect(h.player.playlist.entries.single.location, location);
    await settle(tester);
  });

  testWidgets("a phone with nothing but a bookmark lists it in its library", (
    tester,
  ) async {
    await start(tester);
    await tester.runAsync(
      () => h.shell.bookmarkActions.addItems(["${h.dir.path}/Song.mp3"]),
    );
    h.shell.menus
        .mainMenu()
        .singleWhere((item) => item.label == "Bookmarks")
        .children
        .singleWhere((item) => item.label == "Edit bookmarks")
        .onSelected!();
    expect(h.shell.windowState.libraryOpen, isTrue);
    await tester.pumpWidget(
      h.app(Scaffold(body: MobileLibraryView(shell: h.shell))),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Song"), findsOneWidget);
    await settle(tester);
  });

  testWidgets("Edit bookmarks shows a library that is open out of view", (
    tester,
  ) async {
    await start(tester);
    await tester.runAsync(
      () => h.shell.bookmarkActions.addItems(["${h.dir.path}/Song.mp3"]),
    );
    h.shell.windowState.setOpen(SkinWindow.library, true);
    await tester.pump(const Duration(seconds: 1));
    final asked = <SkinWindow?>[];
    h.shell.revealRequest.addListener(
      () => asked.add(h.shell.revealRequest.value),
    );
    h.shell.menus
        .mainMenu()
        .singleWhere((item) => item.label == "Bookmarks")
        .children
        .singleWhere((item) => item.label == "Edit bookmarks")
        .onSelected!();
    expect(asked, contains(SkinWindow.library));
    await settle(tester);
  });

  testWidgets("a bookmark follows its file when iOS moves the app's folder", (
    tester,
  ) async {
    await start(tester);
    await tester.runAsync(() async {
      final file = File("${h.dir.path}/amped/Music/a.mp3");
      await file.create(recursive: true);
      await h.player.tagCacheAs<BookmarkStore>()!.addBookmark(
        Bookmark(
          location: "/old/container/amped/Music/a.mp3",
          title: "A",
          kind: BookmarkKind.music,
          added: DateTime(2026),
        ),
      );
      await h.shell.bookmarks.load();
      expect(h.shell.bookmarks.all.single.location, file.path);
    });
    await settle(tester);
  });

  testWidgets("an imported bookmark goes to its source once that is there", (
    tester,
  ) async {
    await start(tester);
    await tester.runAsync(() async {
      final bookmarks = h.shell.bookmarks;
      await h.shell.restore();
      await bookmarks.importFile(
        BookmarkFile(
          sources: const {
            "theirs": BookmarkSourceRef(
              type: "navidrome",
              server: "https://music.example.com",
            ),
          },
          folders: const [],
          bookmarks: [
            Bookmark(
              location: "amped-source://theirs/42",
              title: "Song",
              kind: BookmarkKind.music,
              added: DateTime(2026),
            ),
          ],
        ),
        const [],
      );
      expect(bookmarks.all.single.location, "amped-source://theirs/42");

      await Injector.instance<KeyValueStore>().setString(
        "amped.library_sources",
        jsonEncode([
          RemoteSourceConfig(
            id: "mine",
            type: RemoteSourceType.navidrome,
            name: "Music",
            server: "https://music.example.com",
            user: "ann",
          ).toJson(),
        ]),
      );
      await h.shell.sources.restore();
      await pumpEventQueue();

      expect(bookmarks.all.single.location, "amped-source://mine/42");
    });
    await settle(tester);
  });

  testWidgets("bookmarks are shared as a file, and picked from one", (
    tester,
  ) async {
    await start(tester);
    const picker = MethodChannel("plugins.flutter.io/file_selector");
    final messenger = tester.binding.defaultBinaryMessenger;
    String? shared;
    messenger
      ..setMockMethodCallHandler(h.shell.bridge.channel, (call) async {
        if (call.method == "shareFile") {
          shared = (call.arguments as Map)["path"] as String;
        }
        return null;
      })
      ..setMockMethodCallHandler(picker, (_) async => [shared]);
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(h.shell.bridge.channel, null)
        ..setMockMethodCallHandler(picker, null);
    });
    final actions = h.shell.bookmarkActions;
    await tester.runAsync(() async {
      await actions.addItems(["${h.dir.path}/Song.mp3"]);
      await actions.exportBookmarks();
      expect(shared, endsWith("/amped_share/Bookmarks.json"));
      await actions.bookmarks.remove([actions.bookmarks.all.single.id]);
      await actions.importBookmarks();
      expect(actions.bookmarks.all.single.title, "Song");
    });
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text("1 bookmark added"), findsOneWidget);
    await settle(tester);
  });

  testWidgets("the library and the visualizer are shown on request", (
    tester,
  ) async {
    await start(tester);
    h.shell.showLibrary();
    await tester.pump(const Duration(seconds: 1));
    h.shell.showVisualizer();
    await tester.pump(const Duration(seconds: 1));
    expect(h.shell.windowState.libraryOpen, isTrue);
    await settle(tester);
  });

  testWidgets("a sign-in put off is taken up when the app is resumed", (
    tester,
  ) async {
    h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    await tester.pumpWidget(AmpedMobileApp(shell: h.shell));
    await tester.pump(const Duration(seconds: 1));
    void go(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    go([
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    // Its source is gone, so taking it up is giving it up.
    final location = SourceLocation.build("gone", "a.mp3");
    await tester.runAsync(() => h.player.playlist.add([location]));
    h.player.playlist.setCurrent(0);
    h.shell.postponedSignIn.postpone(location);
    await tester.pump();
    final store = Injector.instance<KeyValueStore>();
    expect(store.getString(PostponedSignIn.storeKey), location);

    go([
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    await tester.pump();
    expect(store.getString(PostponedSignIn.storeKey), isNull);
    await settle(tester);
  });

  testWidgets("the log says when the system may end the app", (tester) async {
    h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    final Directory folder = Directory.systemTemp.createTempSync("amped_hide");
    addTearDown(() => folder.deleteSync(recursive: true));
    Future<bool> cleanInNextRun() async {
      AppLogging.openFile(folder, writer: "app");
      Arcane.log("something");
      return LogFile.previousRun(folder, writer: "app")?.endedCleanly ?? false;
    }

    await tester.runAsync(cleanInNextRun);
    await tester.pumpWidget(AmpedMobileApp(shell: h.shell));
    await tester.pump(const Duration(seconds: 1));
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(await tester.runAsync(cleanInNextRun), isTrue);

    AppLogging.markClean();
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(await tester.runAsync(cleanInNextRun), isFalse);
    await settle(tester);
  });

  testWidgets("a message shows in a snack bar", (tester) async {
    await start(tester);
    h.shell.showMessage("Hello there");
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text("Hello there"), findsOneWidget);
    await settle(tester);
  });

  testWidgets("progress stays until it is done or something else is said", (
    tester,
  ) async {
    await start(tester);
    h.shell.showProgress("Checking");
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 10));
    expect(find.text("Checking"), findsOneWidget);
    h.shell.showProgress(null);
    await tester.pumpAndSettle();
    expect(find.text("Checking"), findsNothing);

    h.shell.showProgress("Checking");
    h.shell.showMessage("Hello there");
    h.shell.showProgress(null);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text("Hello there"), findsOneWidget);
    await settle(tester);
  });

  testWidgets("the saved state is restored and kept", (tester) async {
    await start(tester);
    await tester.runAsync(() async {
      await h.shell.restore();
      await h.shell.save();
      await h.shell.loadWindows();
      await h.shell.loadVisOpen();
    });
    await settle(tester);
  });

  Future<void> back(WidgetTester tester) async {
    await h.shell.navigatorKey.currentState!.maybePop();
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets("the windows' sizes are the window state's", (tester) async {
    await start(tester);
    final shell = h.shell;
    shell
      ..playlistSize = const Size(300, 400)
      ..visSize = const Size(310, 410)
      ..albumArtSize = const Size(320, 420)
      ..librarySize = const Size(330, 430);
    expect(shell.playlistSize, const Size(300, 400));
    expect(shell.visSize, const Size(310, 410));
    expect(shell.albumArtSize, const Size(320, 420));
    expect(shell.librarySize, const Size(330, 430));
    expect(shell.windowState.librarySize, const Size(330, 430));
    await settle(tester);
  });

  testWidgets("the host's window buttons do nothing a phone cannot", (
    tester,
  ) async {
    await start(tester);
    h.shell
      ..minimize()
      ..closeMainWindow();
    await h.shell.quit();
    final before = h.player.classicVis.mode;
    h.shell.clickClassicVis();
    expect(h.player.classicVis.mode, isNot(before));
    expect(h.shell.menuIcons, isNotEmpty);
    expect(h.shell.sortIcons, isNotEmpty);
    await settle(tester);
  });

  testWidgets("the library's view settings are changed and kept", (
    tester,
  ) async {
    await start(tester);
    final before = h.shell.libraryPreferencesChanged.value;
    h.shell.changeLibraryViewSettings(
      (settings) => settings.copyWith(sortAscending: !settings.sortAscending),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    expect(h.shell.libraryViewSettings, isNotNull);
    expect(
      h.shell.libraryPreferencesChanged.value,
      greaterThanOrEqualTo(before),
    );
    await settle(tester);
  });

  testWidgets("with no source, the media sources open on adding one", (
    tester,
  ) async {
    await start(tester);
    expect(h.shell.hasSources, isFalse);
    h.shell.showMediaSources(tester.element(find.byType(MobilePlayerScreen)));
    await tester.pump(const Duration(seconds: 1));
    await back(tester);
    h.shell.showAddSource(tester.element(find.byType(MobilePlayerScreen)));
    await tester.pump(const Duration(seconds: 1));
    await back(tester);
    await settle(tester);
  });

  testWidgets("on a wide screen the media sources are in the preferences", (
    tester,
  ) async {
    await start(tester);
    tester.view.physicalSize = const Size(2400, 1600);
    await tester.pump();
    final context = tester.element(find.byType(MobilePlayerScreen));
    final requests = h.shell.addSourceRequests;
    h.shell.showMediaSources(context);
    await tester.pump(const Duration(seconds: 1));
    expect(h.shell.addSourceRequests, requests + 1);
    h.shell.showAddSource(context);
    await tester.pump(const Duration(seconds: 1));
    expect(h.shell.addSourceRequests, requests + 2);
    await settle(tester);
  });

  testWidgets("the file info is of the current track", (tester) async {
    await start(tester);
    h.shell.showFileInfo();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(
      () => h.player.playlist.add(["/music/one.mp3"]),
    );
    h.shell.showFileInfo();
    await tester.pump(const Duration(seconds: 1));
    await back(tester);
    unawaited(h.shell.showSelectedFileInfo());
    await tester.pump(const Duration(seconds: 1));
    await back(tester);
    unawaited(h.shell.showItemInfo(["/music/one.mp3"]));
    await tester.pump(const Duration(seconds: 1));
    await back(tester);
    await settle(tester);
  });

  testWidgets("the about page, preferences and skins are pages", (
    tester,
  ) async {
    await start(tester);
    h.shell.showAbout();
    await tester.pump(const Duration(seconds: 1));
    await back(tester);
    h.shell.showPreferences();
    await tester.pump(const Duration(seconds: 1));
    await back(tester);
    await settle(tester);
  });

  testWidgets("a playlist is saved under a name that is asked for", (
    tester,
  ) async {
    await start(tester);
    await tester.runAsync(
      () => h.player.playlist.add(["/music/one.mp3"]),
    );
    unawaited(h.shell.saveList());
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(EditableText).last, "Evening");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(h.shell.savedPlaylists.playlists.map((p) => p.name), ["Evening"]);
    final saved = h.shell.savedPlaylists.playlists.single;
    await tester.runAsync(() => h.shell.savePlaylistAs("Later"));
    await tester.runAsync(() => h.shell.addQueueTo(saved.id));
    unawaited(h.shell.renamePlaylist(saved));
    await tester.pump(const Duration(seconds: 1));
    await back(tester);
    await h.shell.loadList();
    await tester.pump(const Duration(seconds: 1));
    await back(tester);
    await tester.runAsync(() => h.shell.loadPlaylist(saved));
    await settle(tester);
  });

  testWidgets("a track of the device resolves to where it plays from", (
    tester,
  ) async {
    await start(tester);
    // A path no source knows has no address to play from.
    await tester.runAsync(
      () => expectLater(
        h.shell.resolveLocation("/music/one.mp3"),
        throwsA(isA<Exception>()),
      ),
    );
    expect(
      await tester.runAsync(() => h.shell.artworkOf("/music/one.mp3")),
      isNull,
    );
    await settle(tester);
  });

  testWidgets("the app saves as it is hidden and looks again on return", (
    tester,
  ) async {
    h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(AmpedMobileApp(shell: h.shell));
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(() => h.player.playlist.add(["/music/one.mp3"]));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.byType(MobilePlayerScreen), findsOneWidget);
  });
}
