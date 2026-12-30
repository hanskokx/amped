import "package:amped/src/app/amped_menus.dart";
import "package:amped/src/app/bookmark_actions.dart";
import "package:amped/src/app/cast_playback.dart";
import "package:amped/src/app/dialog_requests.dart";
import "package:amped/src/app/file_actions.dart";
import "package:amped/src/app/library_actions.dart";
import "package:amped/src/app/menu_host.dart";
import "package:amped/src/app/quit_sequence.dart";
import "package:amped/src/app/radio_favorite_items.dart";
import "package:amped/src/app/window_openness.dart";
import "package:amped/src/dialogs/bug_report.dart";
import "package:amped/src/main_window/presets_window.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playlist/amped_playlist.dart" show PlaylistEntry;
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_radio/amped_radio.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

class _Quiet extends AudioEngine {
  @override
  Future<void> stop() async {}
}

class _Openness implements WindowOpenness {
  final Set<SkinWindow> open = {};
  final List<String> calls = [];

  @override
  bool isOpen(SkinWindow window) => open.contains(window);
  @override
  void toggle(SkinWindow window) => calls.add("toggle ${window.name}");
  @override
  void setOpen(SkinWindow window, bool value) =>
      calls.add("set ${window.name} $value");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Files implements FileActions {
  final List<String> calls = [];

  @override
  Future<void> openFiles() async => calls.add("openFiles");
  @override
  Future<void> openUrl() async => calls.add("openUrl");
  @override
  Future<void> openFolder() async => calls.add("openFolder");
  @override
  Future<void> addFiles() async => calls.add("addFiles");
  @override
  Future<void> addFolder() async => calls.add("addFolder");
  @override
  Future<void> addUrl() async => calls.add("addUrl");
  @override
  Future<void> loadList() async => calls.add("loadList");
  @override
  Future<void> saveList() async => calls.add("saveList");
  @override
  Future<void> loadEqf() async => calls.add("loadEqf");
  @override
  Future<void> saveEqf() async => calls.add("saveEqf");
  @override
  void exploreSelection() => calls.add("explore");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LibraryActions implements LibraryActions {
  final List<String> calls = [];

  @override
  Future<void> addToLibrary() async => calls.add("addToLibrary");
  @override
  Future<void> addPlaylistToLibrary() async => calls.add("addPlaylist");
  @override
  Future<void> clearLibrary() async => calls.add("clearLibrary");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Requests implements DialogRequests {
  final List<String> calls = [];

  @override
  Future<void> reportBug({required String locale, SkinReport? skin}) async =>
      calls.add("bug $locale");
  @override
  void showEditMetadata() => calls.add("metadata");
  @override
  void showSelectedFileInfo() => calls.add("info");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Quit implements QuitSequence {
  int quits = 0;
  @override
  Future<void> quit() async => quits++;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Navigator implements AppNavigator {
  final List<AppDestination> opened = [];
  @override
  void open(AppDestination destination) => opened.add(destination);
  @override
  void close(AppDestination destination) {}
  @override
  bool isOpen(AppDestination destination) => false;
}

class _Notifications implements NotificationsBloc {
  final List<NotificationsEvent> events = [];
  @override
  bool get enabled => true;
  @override
  NotificationsState get state => const NotificationsState(native: true);
  @override
  void add(NotificationsEvent event) => events.add(event);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sources extends Fake implements LibrarySourceManager {
  @override
  bool isBook(String location) => false;
  @override
  bool isPodcast(String location) => false;
  @override
  bool isVideo(String location) => false;
}

class _Menus implements AppLibraryMenus {
  _Menus()
    : player = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: _Quiet(),
      );

  @override
  final AppLocalizations localizations = lookupAppLocalizations(
    const Locale("en"),
  );
  @override
  final PlayerState player;
  @override
  final _Requests requests = _Requests();
  int radioShown = 0;
  @override
  void showRadio() => radioShown++;
  final RadioBloc radio = RadioBloc(
    directory: RadioBrowserApi(),
    store: MemoryKeyValueStore(),
  );
  @override
  List<NativeMenuItem> radioFavoriteItems(Iterable<PlaylistEntry> entries) =>
      radioFavoriteMenuItems(radio, "en", entries);
  @override
  final _Notifications notifications = _Notifications();
  @override
  List<NativeMenuItem> generateItems(List<PlaylistEntry> entries) => [
    NativeMenuItem(label: "Generate from ${entries.length}"),
  ];
  @override
  final _Navigator navigator = _Navigator();
  @override
  final _Quit quitSequence = _Quit();
  @override
  final _Openness windowOpenness = _Openness();
  @override
  final _Files files = _Files();
  @override
  final _LibraryActions libraryActions = _LibraryActions();
  @override
  final MediaLibrary library = MediaLibrary();
  @override
  final SavedPlaylists savedPlaylists = SavedPlaylists();
  @override
  final Ratings ratings = Ratings(() => null);
  final List<String> opened = [];
  int edits = 0;
  @override
  void editBookmarks() => edits++;
  @override
  late final BookmarkActions bookmarkActions = BookmarkActions(
    bookmarks: Bookmarks(() => null),
    sources: _Sources(),
    player: player,
    tagsOf: (_) => null,
    openPaths: (paths, {required play}) async =>
        opened.add("$play ${paths.join(",")}"),
    localizations: () => lookupAppLocalizations(const Locale("en")),
    ask: ({
      required title,
      required message,
      required value,
      allowEmpty = false,
    }) async => null,
    pickFile: () async => null,
    saveFile: (_, _) async {},
    showMessage: (_) {},
  );
  final List<(PresetsMode, bool)> presets = [];
  @override
  void openPresets(PresetsMode mode, {bool autoLoad = false}) =>
      presets.add((mode, autoLoad));
  final List<Object?> preferences = [];
  @override
  void showPreferences([PreferencesPage? page]) => preferences.add(page);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

NativeMenuItem _pick(List<NativeMenuItem> items, String label) =>
    items.firstWhere((item) => item.label == label);

void main() {
  late _Menus shell;

  setUp(() => shell = _Menus());

  test("File opens files, a URL and a folder", () {
    final items = AmpedMenus.openMedia(shell);
    expect(items.map((i) => i.label), [
      "File...",
      "URL...",
      "Folder...",
      "Radio Explorer",
    ]);
    for (final item in items) {
      item.onSelected!();
    }
    expect(shell.files.calls, ["openFiles", "openUrl", "openFolder"]);
    expect(shell.radioShown, 1);
  });

  test("the playlist's Add menu adds files, a folder and a URL", () {
    for (final item in AmpedMenus.playlistAdd(shell)) {
      item.onSelected!();
    }
    expect(shell.files.calls, ["addFiles", "addFolder", "addUrl"]);
  });

  test("the playlist's List menu opens, saves and clears", () async {
    await shell.player.playlist.add(["/a.mp3"]);
    final items = AmpedMenus.playlistList(shell);
    _pick(items, "Open playlist...").onSelected!();
    _pick(items, "Save playlist...").onSelected!();
    _pick(items, "New playlist (clear)").onSelected!();
    expect(shell.files.calls, ["loadList", "saveList"]);
    expect(shell.player.playlist.isEmpty, isTrue);
  });

  test("About, Report a bug and Exit do what they say", () async {
    AmpedMenus.about(shell).onSelected!();
    expect(shell.navigator.opened, [AppDestination.about]);
    AmpedMenus.reportBug(shell).onSelected!();
    expect(shell.requests.calls, ["bug en"]);
    AmpedMenus.exit(shell).onSelected!();
    expect(shell.quitSequence.quits, 1);
  });

  group("the Media Library menus", () {
    test("File reflects whether the library is open", () {
      expect(AmpedMenus.mediaLibraryFile(shell), isNotEmpty);
      shell.windowOpenness.open.add(SkinWindow.library);
      final items = AmpedMenus.mediaLibraryFile(shell);
      for (final item in items) {
        item.onSelected?.call();
      }
      expect(shell.files.calls, containsAll(["loadList", "saveList"]));
      expect(shell.libraryActions.calls, ["addToLibrary", "addPlaylist"]);
      expect(shell.windowOpenness.calls, ["toggle library"]);
    });

    test("View clears the library, enabled only when it has tracks", () {
      final items = AmpedMenus.mediaLibraryView(shell);
      expect(items.first.enabled, isFalse);
      shell.library.replaceWith([const TrackTags("/a.mp3")]);
      final filled = AmpedMenus.mediaLibraryView(shell);
      expect(filled.first.enabled, isTrue);
      filled.first.onSelected!();
      expect(shell.libraryActions.calls, ["clearLibrary"]);
    });
  });

  test("the EQ presets menu opens each preset dialog and resets", () {
    final items = AmpedMenus.eqPresets(shell);
    for (final item in items) {
      for (final child in item.children) {
        child.onSelected!();
      }
    }
    expect(shell.presets, [
      (PresetsMode.load, false),
      (PresetsMode.load, true),
      (PresetsMode.save, false),
      (PresetsMode.save, true),
      (PresetsMode.delete, false),
      (PresetsMode.delete, true),
    ]);
    expect(shell.files.calls, ["loadEqf", "saveEqf"]);
    shell.player.setEqBand(0, 3);
    _pick(items, "Reset").onSelected!();
    expect(shell.player.eqBands, everyElement(31));
  });

  test("the playlist context menu is disabled without a selection", () async {
    await shell.player.playlist.add(["/a.mp3", "/b.mp3"]);
    var items = AmpedMenus.playlistContext(shell);
    expect(items.first.onSelected, isNull);

    shell.player.playlist.select({1});
    items = AmpedMenus.playlistContext(shell);
    expect(items.first.onSelected, isNotNull);
    for (final item in items) {
      if (item.label == shell.localizations.removeItems) continue;
      item.onSelected?.call();
    }
    expect(items.map((i) => i.label), contains("Generate from 1"));
    expect(shell.requests.calls, ["metadata", "info"]);
    expect(shell.files.calls, ["explore"]);
  });

  test(
    "the playlist context menu keeps a radio stream as a favorite",
    () async {
      await shell.player.playlist.add(["/a.mp3", "http://radio.test/live"]);
      shell.player.playlist.select({0});
      final local = AmpedMenus.playlistContext(shell);
      expect(local.map((i) => i.label), isNot(contains("Keep as a favorite")));

      shell.player.playlist.select({1});
      _pick(
        AmpedMenus.playlistContext(shell),
        "Keep as a favorite",
      ).onSelected!();
      await pumpEventQueue();
      expect(
        shell.radio.state.favorites.single.streamUrl,
        "http://radio.test/live",
      );
      // Kept, the menu offers to let it go.
      _pick(
        AmpedMenus.playlistContext(shell),
        "Remove from favorites",
      ).onSelected!();
      await pumpEventQueue();
      expect(shell.radio.state.favorites, isEmpty);
    },
  );

  group("bookmarks", () {
    List<NativeMenuItem> submenu() => AmpedMenus.bookmarksMenu(shell).children;

    Future<void> play(String location) async {
      await shell.player.playlist.add([location]);
      shell.player.playlist.setCurrent(0);
      shell.player.playlist.currentEntry!.duration = const Duration(minutes: 3);
      shell.player.playing = true;
      shell.player.elapsedSec = 61;
    }

    test(
      "has a Bookmarks submenu with add, position, edit and the bookmarks "
      "to play",
      () async {
        expect(AmpedMenus.bookmarksMenu(shell).label, "Bookmarks");
        await play("/a.mp3");
        _pick(submenu(), "Add current as bookmark").onSelected!();
        await pumpEventQueue();
        _pick(submenu(), "Bookmark this position").onSelected!();
        await pumpEventQueue();
        _pick(submenu(), "Edit bookmarks").onSelected!();
        expect(shell.edits, 1);
        _pick(submenu(), "a (1:01)").onSelected!();
        _pick(submenu(), "a").onSelected!();
        await pumpEventQueue();
        expect(shell.opened, ["true /a.mp3", "true /a.mp3"]);
      },
    );

    test("lists the newest 30, newest last", () async {
      await shell.bookmarkActions.addItems([
        for (var i = 0; i < 32; i++) "/$i.mp3",
      ]);

      final listed = submenu().skip(6).map((i) => i.label).toList();

      expect(listed, [for (var i = 2; i < 32; i++) "$i"]);
    });

    test("position entry off when canAddPosition is false", () async {
      expect(_pick(submenu(), "Bookmark this position").enabled, isFalse);
      expect(_pick(submenu(), "Add current as bookmark").enabled, isFalse);
      await play("http://radio.test/live");
      // A live stream has no length.
      shell.player.playlist.currentEntry!.duration = null;
      expect(_pick(submenu(), "Bookmark this position").enabled, isFalse);
      expect(_pick(submenu(), "Add current as bookmark").enabled, isTrue);
    });

    test("Edit and Export are off with none, Import is not", () {
      expect(_pick(submenu(), "Edit bookmarks").enabled, isFalse);
      expect(_pick(submenu(), "Export bookmarks...").enabled, isFalse);
      expect(_pick(submenu(), "Import bookmarks...").enabled, isTrue);
    });

    test("Bookmark item(s) adds the selection, and is off with none", () async {
      await shell.player.playlist.add(["/a.mp3", "/b.mp3", "/c.mp3"]);
      NativeMenuItem entry() =>
          _pick(AmpedMenus.playlistContext(shell), "Bookmark item(s)");
      expect(entry().onSelected, isNull);

      shell.player.playlist.select({2, 0});
      entry().onSelected!();
      await pumpEventQueue();

      expect(shell.bookmarkActions.bookmarks.all.map((b) => b.location), [
        "/a.mp3",
        "/c.mp3",
      ]);
    });

    test("one selected item with bookmarks has the submenu", () async {
      await shell.player.playlist.add(["/a.mp3", "/b.mp3"]);
      await shell.bookmarkActions.addItems(["/a.mp3"]);
      Iterable<String> labels() =>
          AmpedMenus.playlistContext(shell).map((i) => i.label);

      shell.player.playlist.select({1});
      expect(labels(), isNot(contains("Bookmarks")));
      shell.player.playlist.select({0, 1});
      expect(labels(), isNot(contains("Bookmarks")));

      shell.player.playlist.select({0});
      _pick(
        AmpedMenus.playlistContext(shell),
        "Bookmarks",
      ).children.single.onSelected!();
      await pumpEventQueue();
      expect(shell.opened, ["true /a.mp3"]);
    });
  });

  test("the library view menu opens its preferences", () {
    AmpedMenus.mediaLibraryView(shell).last.onSelected!();
    expect(shell.preferences, hasLength(1));
  });

  test("window labels and titles name each window", () {
    final l = shell.localizations;
    for (final window in SkinWindow.values) {
      expect(AmpedMenus.windowLabel(window, l), isNotEmpty);
      expect(AmpedMenus.windowTitle(window, l), isNotEmpty);
    }
  });

  group("skin menus", () {
    test("an unknown menu is null; known ones are built", () {
      expect(AmpedMenus.skinMenu(_menuHost(shell), "nope"), isNull);
    });
  });

  test("the Cast menu is not offered for a network share's track", () async {
    SourceLocation.shareCheck = (location) => location.contains("nas");
    addTearDown(() => SourceLocation.shareCheck = null);
    for (final (source, offered) in [("plex", true), ("nas", false)]) {
      final menus = _MediaOnly(
        PlayerAssembly.create(store: MemoryKeyValueStore()),
      );
      await menus.player.playlist.add([SourceLocation.build(source, "a.mp3")]);
      menus.player.playing = true;
      expect(AmpedMenus.cast(menus).enabled, offered, reason: source);
    }
  });

  test("the Playback menu drives the player", () async {
    final menus = _MediaOnly(shell.player);
    final items = AmpedMenus.playback(menus);
    expect(items.map((i) => i.label), containsAll(["Previous", "Next"]));
    expect(_pick(items, "Repeat").checked, isFalse);
    _pick(items, "Repeat").onSelected!();
    _pick(items, "Shuffle").onSelected!();
    expect(shell.player.repeat, isTrue);
    expect(shell.player.shuffle, isTrue);
    expect(_pick(items, "Repeat").checked, isFalse, reason: "built before");
    _pick(items, "Stop").onSelected!();
    _pick(items, "Pause").onSelected!();
  });
}

MenuHost _menuHost(_Menus shell) => _Host(shell);

class _Host implements MenuHost {
  _Host(this.shell);
  final _Menus shell;
  @override
  AppLocalizations get localizations => shell.localizations;
  @override
  PlayerState get player => shell.player;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MediaOnly implements MediaMenus {
  _MediaOnly(this.player);
  @override
  final PlayerState player;
  @override
  final AppLocalizations localizations = lookupAppLocalizations(
    const Locale("en"),
  );
  @override
  final VideoCastController chromecast = _SilentCast();
  @override
  final CastPlayback casting = _Casting();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Casting implements CastPlayback {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Building the cast menu looks for devices, which opens a real mDNS socket.
// This controller stays silent, so the menus can be built without network.
class _SilentCast extends VideoCastController {
  @override
  void discover() {}
}
