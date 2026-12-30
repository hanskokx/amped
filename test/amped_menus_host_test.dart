import "dart:typed_data";

import "package:amped/src/app/amped_menus.dart";
import "package:amped/src/app/bookmark_actions.dart";
import "package:amped/src/app/cast_playback.dart";
import "package:amped/src/app/cover_art.dart";
import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/menu_host.dart";
import "package:amped/src/app/quit_sequence.dart";
import "package:amped/src/app/tray_popup.dart";
import "package:amped/src/app/video_window.dart";
import "package:amped/src/app/window_openness.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/player/album_art.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" hide VideoWindow;
import "package:amped_core/amped_core.dart" show AppDestination, AppNavigator;
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

class _Quiet extends AudioEngine {
  @override
  Future<void> stop() async {}
}

class _Skins implements SkinManager {
  @override
  List<SkinInfo> get sortedSkins => const [];
  @override
  SkinInfo get active => const SkinInfo(name: "Amped Classic");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Wasabi implements WasabiHost {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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

class _Tray extends ChangeNotifier implements TrayController {
  _Tray(this.prefs);
  final TrayMiniPlayerPrefs prefs;
  bool isActive = false;
  bool isHidden = false;
  int toggled = 0;
  @override
  TrayMiniPlayerPrefs get miniPlayer => prefs;
  @override
  bool get active => isActive;
  @override
  bool get hidden => isHidden;
  @override
  void toggleWindows() => toggled++;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Popup implements TrayPopup {
  @override
  bool get reachable => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Artwork implements TrayArtwork {
  @override
  Uint8List? of(String? location) => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DialogManager implements DialogManager {
  @override
  final Map<AmpedDialog, AppWindowController> windows = {};
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _VideoWindow implements VideoWindow {
  final List<String> calls = [];
  @override
  void zoom(double factor) => calls.add("zoom $factor");
  @override
  void toggleFullscreen() => calls.add("fullscreen");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Art implements NowPlayingArt {
  int refreshed = 0;
  @override
  void refresh() => refreshed++;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Covers implements CoverArt {
  @override
  bool get canGetAlbumArt => true;
  @override
  Future<void> getAlbumArt() async {}
  @override
  void openAlbumArtFolder() {}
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

class _Sources extends Fake implements LibrarySourceManager {}

/// Everything the menus read, with the player and the skin real.
class _Host implements MenuHost {
  _Host(this.tray)
    : player = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: _Quiet(),
      );

  @override
  final _Tray tray;
  @override
  final PlayerState player;
  @override
  final AppLocalizations localizations = lookupAppLocalizations(
    const Locale("en"),
  );
  @override
  final Skin skin = ClassicSkin(
    const SkinInfo(name: "Amped Classic"),
    ClassicSkinData(name: "Amped Classic", images: const {}),
  );
  @override
  final SkinManager skins = _Skins();
  @override
  final WasabiHost wasabiHost = _Wasabi();
  @override
  WasabiScriptRuntime? get wasabiScripts => null;
  @override
  final _Openness windowOpenness = _Openness();
  @override
  final _Notifications notifications = _Notifications();
  @override
  final _Quit quitSequence = _Quit();
  @override
  final _Navigator navigator = _Navigator();
  @override
  final _DialogManager dialogManager = _DialogManager();
  @override
  final VideoWindow videoWindow = _VideoWindow();
  @override
  final _Art albumArt = _Art();
  @override
  final _Covers covers = _Covers();
  @override
  final VideoCastController chromecast = _SilentCast();
  @override
  final CastPlayback casting = _Casting();
  @override
  final SavedPlaylists savedPlaylists = SavedPlaylists();
  @override
  final MediaLibrary library = MediaLibrary();
  @override
  final Ratings ratings = Ratings(() => null);
  @override
  void editBookmarks() {}
  @override
  late final BookmarkActions bookmarkActions = BookmarkActions(
    bookmarks: Bookmarks(() => null),
    sources: _Sources(),
    player: player,
    tagsOf: (_) => null,
    openPaths: (_, {required play}) async {},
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
  @override
  final TrayPopup trayPopup = _Popup();
  @override
  final TrayArtwork trayArtwork = _Artwork();
  @override
  int get skinAccent => 0xFF112233;
  @override
  bool albumArtLockAspect = true;
  @override
  void toggleAlbumArtLockAspect() => albumArtLockAspect = !albumArtLockAspect;
  int skinBrowsers = 0;
  @override
  void openSkinBrowser() => skinBrowsers++;
  @override
  void openOnlineSkinBrowser() => skinBrowsers += 10;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

NativeMenuItem _pick(List<NativeMenuItem> items, String label) =>
    items.firstWhere((item) => item.label == label);

void main() {
  late _Host host;

  setUp(() => host = _Host(_Tray(const TrayMiniPlayerPrefs())));

  test("the main menu lists the player's windows and submenus", () {
    final labels = [
      for (final item in AmpedMenus.main(host)) item.label,
    ];
    expect(
      labels,
      containsAll([
        "Skins",
        "Options",
        "Playback",
        "Playlist Editor",
        "Equalizer",
        "Bookmarks",
      ]),
    );
  });

  test("a window entry is checked while its window is open", () {
    host.windowOpenness.open.add(SkinWindow.pl);
    final items = AmpedMenus.windows(host);
    final playlist = _pick(items, "Playlist Editor");
    expect(playlist.checked, isTrue);
    expect(playlist.shortcut, "Alt+E");
    playlist.onSelected!();
    expect(host.windowOpenness.calls, ["toggle pl"]);
    expect(_pick(items, "Equalizer").checked, isFalse);
  });

  test("a classic skin has no layouts to pick", () {
    expect(AmpedMenus.skinLayouts(host), isEmpty);
  });

  group("the Options menu", () {
    test("time display, size and shade follow the player", () {
      var items = AmpedMenus.options(host);
      expect(_pick(items, "Time elapsed").checked, isTrue);
      _pick(items, "Time remaining").onSelected!();
      expect(host.player.timeRemaining, isTrue);
      items = AmpedMenus.options(host);
      expect(_pick(items, "Time remaining").checked, isTrue);
      _pick(items, "Time elapsed").onSelected!();
      expect(host.player.timeRemaining, isFalse);

      _pick(items, "Doublesize mode").onSelected!();
      expect(host.player.uiScale, 2);
      _pick(AmpedMenus.options(host), "Doublesize mode").onSelected!();
      expect(host.player.uiScale, 1);

      _pick(items, "Always On Top").onSelected!();
      expect(host.player.alwaysOnTop, isTrue);
    });

    test("notifications entries send their events", () {
      final items = AmpedMenus.options(host);
      _pick(items, "Playback Notifications").onSelected!();
      _pick(items, "Use System Notifications").onSelected!();
      expect(host.notifications.events, [
        isA<NotificationsEnabledChanged>(),
        isA<NotificationsNativeChanged>(),
      ]);
    });

    test("there are no skin options without scripts", () {
      expect(AmpedMenus.skinOptions(host), isEmpty);
    });
  });

  test("Skins opens the skin browsers", () {
    final items = AmpedMenus.skins(host);
    for (final item in items) {
      if (item.label.endsWith("Browser...")) item.onSelected!();
    }
    expect(host.skinBrowsers, 11);
    expect(AmpedMenus.colorThemes(host), isA<List<NativeMenuItem>>());
  });

  group("the Wasabi-style menu bars", () {
    test("each known menu is built, an unknown one is not", () {
      for (final name in [
        "WA5:File",
        "wa5:play",
        "WA5:Options",
        "wa5:windows",
        "wa5:help",
        "wa5:pe_help",
        "wa5:ml_help",
        "wa5:pe_file",
        "wa5:pe_playlist",
        "wa5:pe_sort",
        "wa5:ml_file",
        "wa5:ml_view",
      ]) {
        expect(AmpedMenus.skinMenu(host, name), isNotNull, reason: name);
      }
      expect(AmpedMenus.skinMenu(host, "wa5:nothing"), isNull);
    });

    test("File ends with Exit, which quits", () {
      final items = AmpedMenus.skinMenu(host, " WA5:FILE ")!;
      items.last.onSelected!();
      expect(host.quitSequence.quits, 1);
    });
  });

  group("the tray menu", () {
    test("hides and shows the windows only while the tray is active", () {
      var items = AmpedMenus.dock(host);
      expect(items.any((i) => i.label == "Hide Amped"), isFalse);

      host.tray.isActive = true;
      items = AmpedMenus.dock(host);
      _pick(items, "Hide Amped").onSelected!();
      expect(host.tray.toggled, 1);

      host.tray.isHidden = true;
      items = AmpedMenus.dock(host);
      expect(items.any((i) => i.label == "Show Amped"), isTrue);
    });

    test("its Windows submenu toggles each window", () {
      final items = AmpedMenus.dock(host);
      final windows = _pick(items, "Windows").children;
      for (final window in windows) {
        window.onSelected!();
      }
      expect(host.windowOpenness.calls, hasLength(windows.length));
      expect(host.windowOpenness.calls.first, "set eq true");
    });

    test("Settings and Quit work", () {
      final items = AmpedMenus.dock(host);
      final settings = _pick(items, "Settings").children;
      _pick(settings, "Always On Top").onSelected!();
      _pick(settings, "Playback Notifications").onSelected!();
      _pick(settings, "Use System Notifications").onSelected!();
      expect(host.player.alwaysOnTop, isTrue);
      expect(host.notifications.events, hasLength(2));
      _pick(items, "Quit").onSelected!();
      expect(host.quitSequence.quits, 1);
    });

    test("About Amped sits above Quit and opens the about page", () {
      final items = AmpedMenus.dock(host);
      final about = _pick(items, "About Amped");
      expect(items.indexOf(about), items.indexOf(_pick(items, "Quit")) - 1);
      about.onSelected!();
      expect(host.navigator.opened, [AppDestination.about]);
    });

    test("window shade and double size follow the player", () {
      final items = AmpedMenus.dock(host);
      _pick(items, "Window Shade").onSelected!();
      expect(host.player.allShadesShaded, isTrue);
      _pick(items, "Doublesize mode").onSelected!();
      expect(host.player.uiScale, 2);
    });
  });

  group("the mini-player", () {
    test("is absent when turned off", () {
      final off = _Host(_Tray(const TrayMiniPlayerPrefs(enabled: false)));
      expect(AmpedMenus.miniPlayerCard(off), isNull);
      expect(AmpedMenus.miniPlayer(off), isEmpty);
    });

    test("shows what plays, and its buttons drive the player", () async {
      await host.player.playlist.add(["/music/a.mp3", "/music/b.mp3"]);
      final card = AmpedMenus.miniPlayerCard(host)!;
      expect(card, isNotNull);
      card.onShuffle();
      expect(host.player.shuffle, isTrue);
      card.onRepeat();
      expect(host.player.repeatValue, 1);
      card.onRepeat();
      expect(host.player.repeatValue, -1);
      card.onRepeat();
      expect(host.player.repeatValue, 0);
      card.onNext();
      card.onPrevious();
      card.onTogglePlay();
    });

    test("is empty without tracks too", () {
      expect(AmpedMenus.miniPlayerCard(host), isNotNull);
    });
  });

  group("the video menu", () {
    test("offers the zoom buttons of a classic window, and no tracks", () {
      final items = AmpedMenus.video(host);
      expect(_pick(items, "1x").enabled, isFalse);
      expect(_pick(items, "Audio track").enabled, isFalse);
      expect(_pick(items, "Subtitles").enabled, isFalse);
      expect(_pick(items, "Fullscreen").enabled, isFalse);
      _pick(items, "Always on top (Video only)").onSelected!();
      expect(host.player.videoAlwaysOnTop, isTrue);
    });

    test("omits the zoom buttons when the video has its own window", () {
      host.dialogManager.windows[AmpedDialog.video] = _Controller();
      final items = AmpedMenus.video(host);
      expect(items.any((i) => i.label == "1x"), isFalse);
    });

    test("with every window on top the entry turns it off", () {
      host.player.setAlwaysOnTop(true);
      final entry = _pick(AmpedMenus.video(host), "Always On Top");
      expect(entry.checked, isTrue);
      entry.onSelected!();
      expect(host.player.alwaysOnTop, isFalse);
    });
  });

  group("the album art menu", () {
    test("refreshes, and can lock the aspect ratio", () {
      final items = AmpedMenus.albumArt(host, lockAspect: true);
      _pick(items, "Refresh album art").onSelected!();
      expect(host.albumArt.refreshed, 1);
      expect(_pick(items, "Open folder").enabled, isFalse);
      _pick(items, "Lock aspect ratio").onSelected!();
      expect(host.albumArtLockAspect, isFalse);
    });

    test("leaves the lock out for a modern skin", () {
      final items = AmpedMenus.albumArt(host, lockAspect: false);
      expect(items.any((i) => i.label == "Lock aspect ratio"), isFalse);
    });
  });
}

class _Controller implements AppWindowController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
