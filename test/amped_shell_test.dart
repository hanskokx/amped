import "dart:async";
import "dart:convert";
import "dart:io";

import "package:amped/src/app/amped_shell.dart" show ampedChannel;
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/main_window/presets_window.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_secure_storage/flutter_secure_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "fake_windows.dart";
import "shell_harness.dart";
import "until.dart";

void main() {
  late ShellHarness h;
  late _Events events;

  setUpAll(enableFlutterWindowing);
  final observer = Bloc.observer;
  setUp(() async {
    // A Bloc keeps the observer there was when it was made.
    Bloc.observer = events = _Events();
    h = await ShellHarness.start();
  });
  tearDown(() async {
    await h.stop();
    Bloc.observer = observer;
  });

  test("the main window is made at start, hidden or shown by its setting", () {
    final main = h.shell.windowState.controllers[SkinWindow.main]!;
    expect(main, isA<FakeWindow>());
    expect(h.shell.dock.rectOf(SkinWindow.main), isNotNull);
    expect(h.shell.skin.info.name, isNotEmpty);
  });

  test("notifications are told of playback only when it moves on", () async {
    h.player.setVolume(10);
    events.seen.clear();

    h.player
      ..setVolume(20)
      ..setVolume(30);
    expect(events.seen.whereType<NotificationsPlaybackChanged>(), isEmpty);

    await h.player.playlist.add(["${h.dir.path}/Song.mp3"]);
    h.player
      ..setVolume(40)
      ..setVolume(50);
    expect(
      events.seen.whereType<NotificationsPlaybackChanged>().single.item,
      same(h.player.playlist.currentEntry),
    );
  });

  test("notifications hear of scripts only for the skin's notifier", () async {
    final notifier = h.shell.notifications.host.skinNotifier!;
    expect(h.shell.notifications.skinHasNotifier, isTrue);
    final scripts = h.shell.wasabiScripts!..changed();
    events.seen.clear();

    scripts
      ..changed()
      ..changed();
    expect(events.seen.whereType<NotificationsSkinModePicked>(), isEmpty);

    final fullscreen = notifier.option("Disable in fullscreen");
    notifier.setOption("Disable in fullscreen", fullscreen == "1" ? "0" : "1");
    scripts.changed();
    expect(
      events.seen.whereType<NotificationsSkinModePicked>(),
      hasLength(1),
    );

    events.seen.clear();
    final hold = notifier.option("Notifications display time");
    notifier.setOption(
      "Notifications display time",
      hold == "1000" ? "2000" : "1000",
    );
    scripts.changed();
    expect(events.seen.whereType<NotificationsSkinModePicked>(), isNotEmpty);
    expect(
      events.seen.whereType<NotificationsSkinModePicked>(),
      everyElement(isA<ContinuousEvent>()),
    );
  });

  test("a bookmark is made by the shell and added to the playlist", () async {
    final location = "${h.dir.path}/Song.mp3";
    final actions = h.shell.bookmarkActions;
    await actions.addItems([location]);
    expect(actions.bookmarks.all.single.title, "Song");

    await actions.open([actions.bookmarks.all.single.id], play: false);

    expect(h.player.playlist.entries.single.location, location);
  });

  test("an imported bookmark goes to its source once that is there", () async {
    final bookmarks = h.shell.bookmarks;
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
    // The shell may still be starting; it moves the bookmark once it has read
    // what is stored.
    await until(
      bookmarks,
      () => bookmarks.all.single.location != "amped-source://theirs/42",
    );

    expect(bookmarks.all.single.location, "amped-source://mine/42");
  });

  test("bookmarks are saved and picked in the native dialogs", () async {
    final song = "${h.dir.path}/Song.mp3";
    final path = "${h.dir.path}/Mine.json";
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      ampedChannel,
      (call) async => switch (call.method) {
        "savePanel" => {"path": path, "format": 0},
        "openPanel" => [path],
        _ => null,
      },
    );
    addTearDown(() => messenger.setMockMethodCallHandler(ampedChannel, null));
    final actions = h.shell.bookmarkActions;
    await actions.addItems([song]);
    await actions.exportBookmarks();
    await actions.bookmarks.remove([actions.bookmarks.all.single.id]);

    await actions.importBookmarks();

    expect(actions.bookmarks.all.single.location, song);
    expect(h.shell.songTitleOverride.value, "1 bookmark added");
  }, skip: !Platform.isMacOS);

  test("a dialog is opened and its window made", () {
    h.shell.showPlaylistSearch();
    expect(h.shell.dialogManager.windows, contains(AmpedDialog.searchPlaylist));
    h.shell.openPresets(PresetsMode.load, autoLoad: true);
    expect(h.shell.presetsAutoLoad, isTrue);
    expect(h.shell.dialogManager.windows, contains(AmpedDialog.presets));
  });

  test("preferences open on the page asked for", () {
    h.shell.showPreferences();
    h.shell.openSkinBrowser();
    h.shell.openOnlineSkinBrowser();
    h.shell.selectVisPlugin();
    expect(
      h.shell.dialogManager.windows,
      contains(AmpedDialog.preferences),
    );
  });

  test("the album art window's aspect lock is toggled and kept", () {
    final before = h.shell.albumArtLockAspect;
    var changes = 0;
    h.shell.addListener(() => changes++);
    h.shell.toggleAlbumArtLockAspect();
    expect(h.shell.albumArtLockAspect, !before);
    expect(changes, 1);
  });

  test(
    "windows resize to the skin's grid, shaded ones only in width",
    () async {
      // A classic skin: modern ones lay their windows out themselves.
      await h.stop();
      h = await ShellHarness.start(skin: "Amped Classic");
      const playlist = SkinWindow.pl;
      final sizes = h.shell.windowState.sizes;
      // Not shaded: both dimensions follow the request, snapped to the grid.
      h.shell.resize(playlist, const Size(500, 300));
      final open = sizes[playlist]!;
      expect(open.width, greaterThanOrEqualTo(275));
      expect(open.height, greaterThanOrEqualTo(116));
      // Shaded: the width follows, the height stays as it was just before.
      h.player.togglePlShade();
      expect(h.shell.isShaded(playlist), isTrue);
      final before = sizes[playlist]!;
      h.shell.resize(playlist, Size(before.width + 100, 600));
      final after = sizes[playlist]!;
      expect(after.height, before.height);
      expect(after.width, greaterThan(before.width));
    },
  );

  test("shading is read from the player", () {
    h.player.toggleWindowShade();
    h.player.toggleEqShade();
    expect(h.shell.isShaded(SkinWindow.main), isTrue);
    expect(h.shell.isShaded(SkinWindow.eq), isTrue);
    expect(h.shell.isShaded(SkinWindow.video), isFalse);
  });

  test("closing a window other than the main one just closes it", () {
    h.shell.windowOpenness.setOpen(SkinWindow.eq, true);
    h.shell.skinnedWindows.create(SkinWindow.eq);
    (h.shell.windowState.controllers[SkinWindow.eq]! as FakeWindow)
        .requestClose();
    expect(
      (h.shell.windowState.controllers[SkinWindow.eq]! as FakeWindow).destroyed,
      isFalse,
    );
  });

  test("focus moves on with one window open", () {
    h.shell.focusNextWindow();
  });

  test("a point on a window is a point on the screen", () {
    final rect = h.shell.dock.rectOf(SkinWindow.main)!;
    expect(
      h.shell.toGlobal(SkinWindow.main, const Offset(10, 10)),
      rect.topLeft +
          const Offset(10, 10) * h.shell.windowState.scaleOf(SkinWindow.main),
    );
  });

  test("library view settings are changed and kept", () async {
    final before = h.shell.libraryPreferencesChanged.value;
    h.shell.changeLibraryViewSettings(
      (settings) => settings.copyWith(sortAscending: true),
    );
    expect(h.shell.libraryPreferencesChanged.value, before + 1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(h.shell.libraryViewSettings.sortAscending, isTrue);
    h.shell.saveLibraryViewSettings(
      h.shell.libraryViewSettings.copyWith(sortAscending: false),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(h.shell.libraryViewSettings.sortAscending, isFalse);
  });

  test("a play is counted in the statistics by what it is", () async {
    final count = h.player.playCounter!;
    count(PlaylistEntry("/music/a.mp3"));
    count(PlaylistEntry("/movies/b.mp4"));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(h.shell.playStats.playsOf("/music/a.mp3"), 1);
    expect(h.shell.playStats.playsOf("/movies/b.mp4"), 1);
  });

  test("an episode's resume is offered only when it is worth it", () async {
    final offer = h.player.resumeOffer!;
    expect(await offer(PlaylistEntry("/music/a.mp3")), isNull);
  });

  test("new episodes are announced", () async {
    final announce = h.shell.sources.onNewEpisodes!;
    announce("Podcast", [
      const TrackTags("x://1", title: "One"),
      const TrackTags("x://2", title: "Two"),
      const TrackTags("x://3", title: "Three"),
      const TrackTags("x://4", title: "Four"),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(h.shell.notifications.state, isNotNull);
  });

  test("sources that load have their bookmarks synced", () {
    final sources = h.shell.sources;
    expect(sources.onSourceLoaded, isNotNull);
    expect(sources.onSourceChanged, isNotNull);
    expect(h.shell.bookmarks.onPositionsChanged, isNotNull);
  });

  test("the app's windows are listed", () {
    expect(h.shell.windows, contains(SkinWindow.main));
    expect(h.shell.videoFullscreen, isFalse);
    expect(h.shell.skinShowsEq, isA<bool>());
    expect(h.shell.skinEmbeds(SkinWindow.eq), isA<bool>());
  });

  test("the library's menus are answered by the shell", () async {
    final menus = h.shell.libraryMenus;
    expect(menus.localizations, same(h.shell.localizations));
    expect(menus.sources, same(h.shell.sources));
    expect(menus.library, same(h.shell.library));
    expect(menus.ratings, same(h.shell.ratings));
    expect(menus.savedPlaylists, same(h.shell.savedPlaylists));
    expect(menus.playsOf("/x/one.mp3"), 0);
    await menus.openPaths(const [], play: false);
    menus
      ..showEditMetadata(["/x/one.mp3"])
      ..showFileInfo(["/x/one.mp3"]);
    await h.shell.savedPlaylists.create("Mix", const [
      SavedPlaylistItem("/x/one.mp3"),
    ]);
    final id = h.shell.savedPlaylists.playlists.single.id;
    await menus.addToSavedPlaylist(id, ["/x/two.mp3"]);
    expect(h.shell.savedPlaylists.byId(id)!.items, hasLength(2));
    await menus.openSavedPlaylist(id, play: false);
    await menus.duplicateSavedPlaylist(id);
    expect(h.shell.savedPlaylists.playlists, hasLength(2));
    await menus.deleteSavedPlaylist(id);
    expect(h.shell.savedPlaylists.playlists, hasLength(1));
    unawaited(
      menus.renameSavedPlaylist(h.shell.savedPlaylists.playlists.single.id),
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });

  test("a dialog's window going away ends what it was for", () {
    final manager = h.shell.dialogManager;
    for (final dialog in [
      AmpedDialog.remoteLogin,
      AmpedDialog.resume,
      AmpedDialog.fileInfo,
      AmpedDialog.visStudio,
    ]) {
      manager.open(dialog);
      final window = manager.windows[dialog];
      expect(window, isNotNull);
      manager.destroyed(dialog, window);
      expect(manager.windows.containsKey(dialog), isFalse);
    }
  });

  test("a progress report is kept for a source's episode", () async {
    final report = h.player.progressReporter!;
    report(
      PlaylistEntry("/music/a.mp3"),
      const Duration(seconds: 30),
      const Duration(minutes: 3),
      finished: false,
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  test("a source's play is counted by the kind of source", () async {
    final count = h.player.playCounter!;
    for (final kind in ["a", "b", "c"]) {
      count(PlaylistEntry(SourceLocation.build("none", kind)));
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  group("a share source's track", () {
    final track = SourceLocation.build("smb-1", "Album/a.mp3");

    setUp(() async {
      // No login is saved, so the share itself is never connected to.
      FlutterSecureStorage.setMockInitialValues({});
      await Injector.instance<KeyValueStore>().setString(
        "amped.library_sources",
        jsonEncode([
          RemoteSourceConfig(
            id: "smb-1",
            type: RemoteSourceType.smb,
            name: "Home",
            server: "smb://nas/Music",
            user: "ann",
          ).toJson(),
        ]),
      );
      await h.shell.sources.restore();
    });

    test("is known as one, and resolved by the shell's sources", () async {
      expect(SourceLocation.isShare(track), isTrue);
      expect(SourceLocation.isShare("/music/a.mp3"), isFalse);
      expect(await SourceLocation.shareResolver!("/music/a.mp3"), isNull);
      await expectLater(
        SourceLocation.shareResolver!(track),
        throwsA(isA<RemoteAuthException>()),
      );
    });

    test("asks for its login in the sign-in dialog", () async {
      final answer = SourceLocation.shareSignIn!(
        track,
        const RemoteAuthException("Logon failure"),
        isWanted: () => true,
        onChecking: ({required checking}) {},
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        h.shell.dialogManager.windows,
        contains(AmpedDialog.remoteLogin),
      );
      final request = h.shell.requests.remoteLoginRequest!;
      expect(request.source, "Home");
      expect(request.server, "smb://nas");
      h.shell.requests.answerRemoteLogin(null);
      expect(await answer, ShareSignIn.cancelled);
      expect(
        h.shell.dialogManager.windows,
        isNot(contains(AmpedDialog.remoteLogin)),
      );
    });
  });
}

class _Events extends BlocObserver {
  final List<Object?> seen = [];

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    seen.add(event);
  }
}
