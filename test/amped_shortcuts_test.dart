import "package:amped/src/app/amped_shell.dart";
import "package:amped/src/app/amped_shortcuts.dart";
import "package:amped/src/app/bookmark_actions.dart";
import "package:amped/src/app/dialog_requests.dart";
import "package:amped/src/app/file_actions.dart";
import "package:amped/src/app/quit_sequence.dart";
import "package:amped/src/app/skinned_windows.dart";
import "package:amped/src/app/window_openness.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

/// What the shell was asked to do, in order.
final List<String> _log = [];

class _Quiet extends AudioEngine {
  @override
  void setPaused(bool paused) {}
  @override
  void setVolume(double volume) {}
  @override
  Future<void> stop() async {}
}

class _Openness implements WindowOpenness {
  @override
  void toggle(SkinWindow window) => _log.add("toggle ${window.name}");
  @override
  void setOpen(SkinWindow window, bool value) =>
      _log.add("setOpen ${window.name} $value");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SkinnedWindows implements SkinnedWindows {
  @override
  void minimize() => _log.add("minimize");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Navigator implements AppNavigator {
  @override
  void open(AppDestination destination) => _log.add("open ${destination.name}");
  @override
  void close(AppDestination destination) {}
  @override
  bool isOpen(AppDestination destination) => false;
}

class _Quit implements QuitSequence {
  @override
  Future<void> quit() async => _log.add("quit");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Files implements FileActions {
  @override
  Future<void> openFiles() async => _log.add("openFiles");
  @override
  Future<void> openFolder() async => _log.add("openFolder");
  @override
  Future<void> openUrl() async => _log.add("openUrl");
  @override
  Future<void> addFiles() async => _log.add("addFiles");
  @override
  Future<void> addFolder() async => _log.add("addFolder");
  @override
  Future<void> addUrl() async => _log.add("addUrl");
  @override
  Future<void> loadList() async => _log.add("loadList");
  @override
  Future<void> saveList() async => _log.add("saveList");
  @override
  void exploreSelection() => _log.add("explore");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Requests implements DialogRequests {
  @override
  void showCurrentFileInfo() => _log.add("currentInfo");
  @override
  void showSelectedFileInfo() => _log.add("selectedInfo");
  @override
  void showEditMetadata() => _log.add("editMetadata");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Bookmarking implements BookmarkActions {
  @override
  Future<void> addSelectedOrCurrent() async => _log.add("bookmark");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Nav implements PlaylistNavigator {
  @override
  void moveCursor(int delta, {required bool extend}) =>
      _log.add("move $delta $extend");
  @override
  void cursorTo(int index, {required bool extend}) =>
      _log.add("cursorTo $index $extend");
  @override
  void page(int direction) => _log.add("page $direction");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Shell implements AmpedShell {
  _Shell(this.player);

  @override
  final PlayerState player;
  @override
  final WindowOpenness windowOpenness = _Openness();
  @override
  final SkinnedWindows skinnedWindows = _SkinnedWindows();
  @override
  final AppNavigator navigator = _Navigator();
  @override
  final QuitSequence quitSequence = _Quit();
  @override
  final FileActions files = _Files();
  @override
  final DialogRequests requests = _Requests();
  @override
  final BookmarkActions bookmarkActions = _Bookmarking();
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
  PlaylistNavigator? playlistNavigator = _Nav();
  @override
  WasabiScriptRuntime? get wasabiScripts => null;

  @override
  void showPlaylistSearch() => _log.add("search");
  @override
  void showMainMenu() => _log.add("mainMenu");
  @override
  void editBookmarks() => _log.add("editBookmarks");
  @override
  void openSkinBrowser() => _log.add("skinBrowser");
  @override
  void focusNextWindow() => _log.add("focusNext");
  @override
  void toggleVisPlugin() => _log.add("toggleVis");
  @override
  void selectVisPlugin() => _log.add("selectVis");
  @override
  void showMenu(List<NativeMenuItem> items, Offset? position) =>
      _log.add("menu ${items.length}");
  @override
  Offset toGlobal(SkinWindow window, Offset point) => point;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Case {
  const _Case(
    this.key,
    this.expected, {
    required this.control,
    required this.alt,
  });
  final LogicalKeyboardKey key;
  final String expected;
  final bool control;
  final bool alt;
}

void main() {
  late PlayerState player;
  late _Shell shell;

  setUpAll(enableFlutterWindowing);

  setUp(() async {
    _log.clear();
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: _Quiet(),
    );
    shell = _Shell(player);
    await player.playlist.add(["/a.mp3", "/b.mp3", "/c.mp3"]);
  });

  Future<void> pumpWindow(
    WidgetTester tester,
    SkinWindow window, {
    Widget? child,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AmpedShortcuts(
          shell: shell,
          window: window,
          child: child ?? const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump();
    // Only the main window takes the keyboard on its own.
    final inside = find.descendant(
      of: find.byType(AmpedShortcuts),
      matching: find.byType(Focus),
    );
    tester.widget<Focus>(inside.last).focusNode!.requestFocus();
    await tester.pump();
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool control = false,
    bool shift = false,
    bool alt = false,
  }) async {
    if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    if (alt) await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(key);
    if (alt) await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  }

  testWidgets(
    "Ctrl+Alt+B bookmarks the playlist selection, else the current track",
    (tester) async {
      for (final window in [SkinWindow.main, SkinWindow.pl]) {
        _log.clear();
        await pumpWindow(tester, window);
        await press(
          tester,
          LogicalKeyboardKey.keyB,
          control: true,
          alt: true,
        );
        expect(_log, ["bookmark"]);
      }
    },
  );

  testWidgets("Ctrl+Alt+I shows the bookmarks", (tester) async {
    for (final window in [SkinWindow.main, SkinWindow.pl]) {
      _log.clear();
      await pumpWindow(tester, window);
      await press(tester, LogicalKeyboardKey.keyI, control: true, alt: true);
      expect(_log, ["editBookmarks"]);
    }
  });

  group("global keys", () {
    final cases = <String, _Case>{
      "J searches the playlist": const _Case(
        LogicalKeyboardKey.keyJ,
        "search",
        control: false,
        alt: false,
      ),
      "Alt+W toggles the main window": const _Case(
        LogicalKeyboardKey.keyW,
        "toggle main",
        control: false,
        alt: true,
      ),
      "Alt+E toggles the playlist": const _Case(
        LogicalKeyboardKey.keyE,
        "toggle pl",
        control: false,
        alt: true,
      ),
      "Alt+G toggles the equalizer": const _Case(
        LogicalKeyboardKey.keyG,
        "toggle eq",
        control: false,
        alt: true,
      ),
      "Alt+V toggles the video": const _Case(
        LogicalKeyboardKey.keyV,
        "toggle video",
        control: false,
        alt: true,
      ),
      "Alt+L toggles the library": const _Case(
        LogicalKeyboardKey.keyL,
        "toggle library",
        control: false,
        alt: true,
      ),
      "Alt+A toggles the album art": const _Case(
        LogicalKeyboardKey.keyA,
        "toggle albumArt",
        control: false,
        alt: true,
      ),
      "Alt+M minimizes": const _Case(
        LogicalKeyboardKey.keyM,
        "minimize",
        control: false,
        alt: true,
      ),
      "Alt+F opens the main menu": const _Case(
        LogicalKeyboardKey.keyF,
        "mainMenu",
        control: false,
        alt: true,
      ),
      "Alt+S opens the skin browser": const _Case(
        LogicalKeyboardKey.keyS,
        "skinBrowser",
        control: false,
        alt: true,
      ),
      "Ctrl+P opens preferences": const _Case(
        LogicalKeyboardKey.keyP,
        "open preferences",
        control: true,
        alt: false,
      ),
      "Ctrl+F1 opens about": const _Case(
        LogicalKeyboardKey.f1,
        "open about",
        control: true,
        alt: false,
      ),
      "Alt+F4 quits": const _Case(
        LogicalKeyboardKey.f4,
        "quit",
        control: false,
        alt: true,
      ),
      "Ctrl+Tab focuses the next window": const _Case(
        LogicalKeyboardKey.tab,
        "focusNext",
        control: true,
        alt: false,
      ),
      "Ctrl+O opens a list": const _Case(
        LogicalKeyboardKey.keyO,
        "loadList",
        control: true,
        alt: false,
      ),
      "Ctrl+S saves the list": const _Case(
        LogicalKeyboardKey.keyS,
        "saveList",
        control: true,
        alt: false,
      ),
      "Ctrl+K picks a visualization": const _Case(
        LogicalKeyboardKey.keyK,
        "selectVis",
        control: true,
        alt: false,
      ),
      "Alt+K picks a visualization too": const _Case(
        LogicalKeyboardKey.keyK,
        "selectVis",
        control: false,
        alt: true,
      ),
      "Alt+3 shows the current file's info": const _Case(
        LogicalKeyboardKey.digit3,
        "currentInfo",
        control: false,
        alt: true,
      ),
      "L opens files": const _Case(
        LogicalKeyboardKey.keyL,
        "openFiles",
        control: false,
        alt: false,
      ),
      "Ctrl+L opens a URL": const _Case(
        LogicalKeyboardKey.keyL,
        "openUrl",
        control: true,
        alt: false,
      ),
      "Insert opens a folder": const _Case(
        LogicalKeyboardKey.insert,
        "openFolder",
        control: false,
        alt: false,
      ),
      "Numpad 0 opens files": const _Case(
        LogicalKeyboardKey.numpad0,
        "openFiles",
        control: false,
        alt: false,
      ),
      "Ctrl+Numpad 0 opens a URL": const _Case(
        LogicalKeyboardKey.numpad0,
        "openUrl",
        control: true,
        alt: false,
      ),
    };
    cases.forEach((name, spec) {
      testWidgets(name, (tester) async {
        await pumpWindow(tester, SkinWindow.main);
        await press(tester, spec.key, control: spec.control, alt: spec.alt);
        expect(_log, [spec.expected]);
      });
    });

    testWidgets("Shift+L opens a folder, X+Shift opens files", (tester) async {
      await pumpWindow(tester, SkinWindow.main);
      await press(tester, LogicalKeyboardKey.keyL, shift: true);
      await press(tester, LogicalKeyboardKey.keyX, shift: true);
      await press(tester, LogicalKeyboardKey.keyX, control: true);
      expect(_log, ["openFolder", "openFiles", "openUrl"]);
    });

    testWidgets("Ctrl+Shift+K toggles the visualization", (tester) async {
      await pumpWindow(tester, SkinWindow.main);
      await press(tester, LogicalKeyboardKey.keyK, control: true, shift: true);
      expect(_log, ["toggleVis"]);
    });
  });

  group("player keys", () {
    testWidgets("Ctrl+D doubles and restores the size", (tester) async {
      await pumpWindow(tester, SkinWindow.main);
      await press(tester, LogicalKeyboardKey.keyD, control: true);
      expect(player.uiScale, 2);
      await press(tester, LogicalKeyboardKey.keyD, control: true);
      expect(player.uiScale, 1);
    });

    testWidgets("the window options toggle", (tester) async {
      await pumpWindow(tester, SkinWindow.main);
      await press(tester, LogicalKeyboardKey.keyT, control: true);
      await press(tester, LogicalKeyboardKey.keyW, control: true);
      await press(tester, LogicalKeyboardKey.keyW, control: true, alt: true);
      await press(tester, LogicalKeyboardKey.keyW, control: true, shift: true);
      await press(tester, LogicalKeyboardKey.keyA, control: true);
      expect(player.timeRemaining, isTrue);
      expect(player.windowShade, isTrue);
      expect(player.eqShade, isTrue);
      expect(player.plShade, isTrue);
      expect(player.alwaysOnTop, isTrue);
    });

    testWidgets("R and S toggle repeat and shuffle", (tester) async {
      await pumpWindow(tester, SkinWindow.main);
      await press(tester, LogicalKeyboardKey.keyR);
      await press(tester, LogicalKeyboardKey.keyS);
      expect((player.repeat, player.shuffle), (true, true));
    });

    testWidgets("the arrows change the volume", (tester) async {
      await pumpWindow(tester, SkinWindow.main);
      final before = player.volume;
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(player.volume, greaterThan(before));
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(player.volume, lessThan(before));
      await press(tester, LogicalKeyboardKey.numpad8);
      await press(tester, LogicalKeyboardKey.numpad2);
      await press(tester, LogicalKeyboardKey.audioVolumeUp);
      await press(tester, LogicalKeyboardKey.audioVolumeDown);
    });

    testWidgets("the transport keys run without a track playing", (
      tester,
    ) async {
      await pumpWindow(tester, SkinWindow.main);
      for (final key in [
        LogicalKeyboardKey.keyZ,
        LogicalKeyboardKey.keyC,
        LogicalKeyboardKey.keyV,
        LogicalKeyboardKey.keyB,
        LogicalKeyboardKey.numpad4,
        LogicalKeyboardKey.numpad6,
        LogicalKeyboardKey.numpad7,
        LogicalKeyboardKey.numpad9,
        LogicalKeyboardKey.mediaPause,
        LogicalKeyboardKey.mediaStop,
        LogicalKeyboardKey.mediaTrackNext,
        LogicalKeyboardKey.mediaTrackPrevious,
        LogicalKeyboardKey.mediaFastForward,
        LogicalKeyboardKey.mediaRewind,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
      ]) {
        await press(tester, key);
      }
      await press(tester, LogicalKeyboardKey.keyZ, control: true);
      await press(tester, LogicalKeyboardKey.keyB, control: true);
      await press(tester, LogicalKeyboardKey.keyZ, shift: true);
      await press(tester, LogicalKeyboardKey.keyB, shift: true);
      await press(tester, LogicalKeyboardKey.numpad1);
      await press(tester, LogicalKeyboardKey.numpad3);
      await press(tester, LogicalKeyboardKey.keyV, control: true);
      expect(player.order.stopAfterCurrent, isTrue);
      expect(player.playing, isFalse);
    });

    testWidgets("play and space start the first track", (tester) async {
      await pumpWindow(tester, SkinWindow.main);
      await press(tester, LogicalKeyboardKey.keyX);
      await tester.pump();
      expect(player.playlist.currentEntry, isNotNull);
      await press(tester, LogicalKeyboardKey.space);
      await press(tester, LogicalKeyboardKey.numpad5);
      await press(tester, LogicalKeyboardKey.mediaPlayPause);
      await press(tester, LogicalKeyboardKey.mediaPlay);
    });
  });

  group("the playlist's keys", () {
    testWidgets("navigate the list", (tester) async {
      await pumpWindow(tester, SkinWindow.pl);
      await press(tester, LogicalKeyboardKey.arrowUp);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowUp, shift: true);
      await press(tester, LogicalKeyboardKey.arrowDown, shift: true);
      await press(tester, LogicalKeyboardKey.home);
      await press(tester, LogicalKeyboardKey.end);
      await press(tester, LogicalKeyboardKey.pageUp);
      await press(tester, LogicalKeyboardKey.pageDown);
      expect(_log, [
        "move -1 false",
        "move 1 false",
        "move -1 true",
        "move 1 true",
        "cursorTo 0 false",
        "cursorTo 2 false",
        "page -1",
        "page 1",
      ]);
    });

    testWidgets("edit the list", (tester) async {
      await pumpWindow(tester, SkinWindow.pl);
      player.playlist.select({1});
      await press(tester, LogicalKeyboardKey.arrowUp, alt: true);
      await press(tester, LogicalKeyboardKey.arrowDown, alt: true);
      await press(tester, LogicalKeyboardKey.delete);
      expect(player.playlist.length, 2);

      await press(tester, LogicalKeyboardKey.keyA, control: true);
      expect(player.playlist.selected, hasLength(2));
      await press(tester, LogicalKeyboardKey.keyI, control: true);
      expect(player.playlist.selected, isEmpty);
      await press(tester, LogicalKeyboardKey.keyR, control: true);
      await press(tester, LogicalKeyboardKey.keyR, control: true, shift: true);
      await press(
        tester,
        LogicalKeyboardKey.digit1,
        control: true,
        shift: true,
      );
      await press(
        tester,
        LogicalKeyboardKey.digit2,
        control: true,
        shift: true,
      );
      await press(
        tester,
        LogicalKeyboardKey.digit3,
        control: true,
        shift: true,
      );
      await press(tester, LogicalKeyboardKey.keyE, control: true, alt: true);
      await press(tester, LogicalKeyboardKey.delete, alt: true);
      await press(tester, LogicalKeyboardKey.backspace);
      await press(tester, LogicalKeyboardKey.delete, control: true);
      await press(tester, LogicalKeyboardKey.keyA, control: true, alt: true);
      expect(player.alwaysOnTop, isTrue);
      await press(
        tester,
        LogicalKeyboardKey.delete,
        control: true,
        shift: true,
      );
      expect(player.playlist.isEmpty, isTrue);
    });

    testWidgets("Enter plays the selection", (tester) async {
      await pumpWindow(tester, SkinWindow.pl);
      await press(tester, LogicalKeyboardKey.enter);
      player.playlist.select({2, 1});
      await press(tester, LogicalKeyboardKey.enter);
    });

    testWidgets("add and open entries", (tester) async {
      await pumpWindow(tester, SkinWindow.pl);
      await press(tester, LogicalKeyboardKey.keyL);
      await press(tester, LogicalKeyboardKey.keyL, shift: true);
      await press(tester, LogicalKeyboardKey.keyL, control: true);
      await press(tester, LogicalKeyboardKey.insert);
      await press(tester, LogicalKeyboardKey.insert, control: true);
      await press(tester, LogicalKeyboardKey.insert, shift: true);
      await press(tester, LogicalKeyboardKey.keyF, control: true);
      await press(tester, LogicalKeyboardKey.keyE, shift: true);
      await press(tester, LogicalKeyboardKey.digit3, alt: true);
      await press(tester, LogicalKeyboardKey.f4, control: true);
      expect(_log, [
        "addFiles",
        "addFolder",
        "addUrl",
        "addFolder",
        "addFiles",
        "addUrl",
        "explore",
        "editMetadata",
        "selectedInfo",
        "setOpen pl false",
      ]);
    });

    testWidgets("Ctrl+N clears the list", (tester) async {
      await pumpWindow(tester, SkinWindow.pl);
      await press(tester, LogicalKeyboardKey.keyN, control: true);
      expect(player.playlist.isEmpty, isTrue);
    });
  });

  group("the equalizer's keys", () {
    testWidgets("1 raises and Q lowers a band", (tester) async {
      await pumpWindow(tester, SkinWindow.eq);
      final start = player.eqBands[0];
      await press(tester, LogicalKeyboardKey.digit1);
      expect(player.eqBands[0], start - 2);
      await press(tester, LogicalKeyboardKey.keyQ);
      expect(player.eqBands[0], start);
    });

    testWidgets("` and Tab move the preamp", (tester) async {
      await pumpWindow(tester, SkinWindow.eq);
      final start = player.preamp;
      await press(tester, LogicalKeyboardKey.backquote);
      expect(player.preamp, start - 2);
      await press(tester, LogicalKeyboardKey.tab);
      expect(player.preamp, start);
    });

    testWidgets("N and A toggle the EQ and AUTO", (tester) async {
      await pumpWindow(tester, SkinWindow.eq);
      await press(tester, LogicalKeyboardKey.keyN);
      await press(tester, LogicalKeyboardKey.keyA);
      expect((player.eqEnabled, player.eqAuto), (true, true));
    });

    testWidgets("S opens the presets menu", (tester) async {
      await pumpWindow(tester, SkinWindow.eq);
      await press(tester, LogicalKeyboardKey.keyS);
      expect(_log.single, startsWith("menu"));
    });

    testWidgets("Left and Right change the speed, Ctrl+F4 closes", (
      tester,
    ) async {
      await pumpWindow(tester, SkinWindow.eq);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.f4, control: true);
      expect(_log.last, "setOpen eq false");
    });
  });

  testWidgets("X in the video window stops the video", (tester) async {
    await pumpWindow(tester, SkinWindow.video);
    await press(tester, LogicalKeyboardKey.keyX);
    expect(player.playing, isFalse);
  });

  testWidgets("a key a text field uses is left to it", (tester) async {
    await pumpWindow(
      tester,
      SkinWindow.main,
      child: const Material(child: TextField(autofocus: true)),
    );
    await tester.pump();
    await press(tester, LogicalKeyboardKey.keyL);
    expect(_log, isEmpty);
    // A key with Ctrl is still the app's.
    await press(tester, LogicalKeyboardKey.keyO, control: true);
    expect(_log, ["loadList"]);
  });

  testWidgets("a key nothing is bound to is ignored", (tester) async {
    await pumpWindow(tester, SkinWindow.main);
    await press(tester, LogicalKeyboardKey.keyQ);
    expect(_log, isEmpty);
  });

  testWidgets("several windows share the keyboard", (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Expanded(
              child: AmpedShortcuts(
                shell: shell,
                window: SkinWindow.main,
                child: const SizedBox.expand(),
              ),
            ),
            Expanded(
              child: AmpedShortcuts(
                shell: shell,
                window: SkinWindow.pl,
                child: const SizedBox.expand(),
              ),
            ),
          ],
        ),
      ),
    );
    await press(tester, LogicalKeyboardKey.keyJ);
    expect(_log, ["search"]);
    await tester.pumpWidget(const SizedBox());
  });
}
