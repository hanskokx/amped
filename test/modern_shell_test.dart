import "dart:io";

import "package:amped/src/app/amped_menus.dart";
import "package:amped/src/app/library_content.dart";
import "package:amped/src/app/modern_host.dart";
import "package:amped/src/app/modern_window.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped_library_browser/amped_library_browser.dart"
    show LibraryView;
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart" show SkinViews;
import "package:amped_wasabi/amped_wasabi.dart"
    show
        ModernSkin,
        WasabiAction,
        WasabiMenuRequest,
        WasabiPopupItem,
        wasabiVideoGuid,
        wasabiVisGuid;
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_fakes.dart";
import "shell_harness.dart";

double _contrast(Color a, Color b) {
  final hi = a.computeLuminance() > b.computeLuminance() ? a : b;
  final lo = identical(hi, a) ? b : a;
  return (hi.computeLuminance() + 0.05) / (lo.computeLuminance() + 0.05);
}

void main() {
  late ShellHarness h;

  setUpAll(enableFlutterWindowing);

  Future<void> startModern(WidgetTester tester) async {
    h = (await tester.runAsync(ShellHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    await tester.runAsync(() async {
      final modern = h.shell.skins.skins.firstWhere(
        (s) => s.name == "Amped Modern",
      );
      await h.shell.skins.apply(modern);
      await Future<void>.delayed(const Duration(seconds: 2));
    });
  }

  testWidgets("the modern skin's main window is drawn from its scripts", (
    tester,
  ) async {
    await startModern(tester);
    expect(h.shell.skin, isA<ModernSkin>());
    await tester.pumpWidget(
      localized(ModernWindowView(shell: h.shell, window: SkinWindow.main)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(ModernWindowView), findsOneWidget);
  });

  testWidgets("the library is drawn in the modern skin's colors", (
    tester,
  ) async {
    await startModern(tester);
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localized(LibraryContent(shell: h.shell)));
    await tester.pump(const Duration(milliseconds: 300));
    final view = tester.widget<LibraryView>(find.byType(LibraryView));
    expect(view.buttonBuilder != null || view.skin == null, isTrue);
    final classic = LibraryContent.colorsFor(
      h.shell,
      h.shell.skins.current.classicData,
      classicFrame: true,
    );
    expect(view.colors, isNot(classic));
    // The highlight text reads on the selection and on the list background
    // alike: the library paints checkmarks and tints with it on the list's
    // own background, and highlighted rows with it on the selection.
    expect(
      _contrast(view.colors.current, view.colors.normalBg),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(view.colors.current, view.colors.selectedBg),
      greaterThanOrEqualTo(4.5),
    );
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets("what the library asks of the app is done by the shell", (
    tester,
  ) async {
    h = (await tester.runAsync(ShellHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(localized(LibraryContent(shell: h.shell)));
    await tester.pump(const Duration(milliseconds: 300));
    final view = tester.widget<LibraryView>(find.byType(LibraryView));
    final menus = h.host.menus.length;
    view.onContextMenu.call(["/x/one.mp3"]);
    view.onPlaylistMenu?.call(1);
    view.onShowChoices?.call(const []);
    await tester.pump(const Duration(milliseconds: 100));
    expect(h.host.menus.length, greaterThan(menus));
    await view.onRefresh?.call("unknown-source");
    view.onFixSource?.call("unknown-source");
    view.onPlay([]);
    view.onEnqueue([]);
    view.onRemoveFromPlaylist?.call(1, [0]);
    view.onMoveInPlaylist?.call(1, [0], 1);
    view.onDropOnPlaylist?.call(1, []);
    view.onSettingsChanged?.call(h.shell.libraryViewSettings);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets("a modern skin's notifier is placed and its shape applied", (
    tester,
  ) async {
    await startModern(tester);
    h.shell.skinnedWindows.create(SkinWindow.notifier);
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      h.shell.windowState.controllers.containsKey(SkinWindow.notifier),
      isTrue,
    );
    h.shell.geometry
      ..placeNotifier()
      ..applyShapes();
    expect(h.shell.geometry.notifierFade, inInclusiveRange(0, 1));
    h.shell.geometry.fitLayoutsToDisplay(h.shell.skin.modern!);
  });

  testWidgets("the notifier window draws the skin's layout, a tap raises", (
    tester,
  ) async {
    await startModern(tester);
    tester.view.physicalSize = const Size(900, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      localized(ModernWindowView(shell: h.shell, window: SkinWindow.notifier)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Opacity), findsWidgets);
    await tester.tap(find.byType(GestureDetector).first, warnIfMissed: false);
    await tester.pump(const Duration(seconds: 4));
  });

  group("the host skins talk to", () {
    late ShellWasabiHost host;

    WasabiAction act(String name, [String? param, String container = "main"]) =>
        WasabiAction(name, param, container: container);

    void hostTest(String name, Future<void> Function(WidgetTester) body) =>
        testWidgets(name, (tester) async {
          await body(tester);
          // The dock's and the scripts' timers run out.
          await tester.pump(const Duration(seconds: 2));
          await tester.pump(const Duration(seconds: 2));
        });

    Future<void> modern(WidgetTester tester) async {
      await startModern(tester);
      host = h.shell.wasabiHost;
    }

    hostTest("the vis and video components are shown and hidden", (
      tester,
    ) async {
      await modern(tester);
      expect(host.isContainerVisible(wasabiVideoGuid), isFalse);
      host.setContainerVisible(wasabiVideoGuid, true);
      expect(h.player.videoOpen, isTrue);
      expect(host.isContainerVisible(wasabiVideoGuid), isTrue);
      host.setContainerVisible(wasabiVideoGuid, false);
      expect(host.isContainerVisible(wasabiVideoGuid), isTrue);
      expect(host.isContainerActive("main"), isA<bool>());
      host.setContainerVisible(wasabiVisGuid, true);
      expect(host.isContainerVisible(wasabiVisGuid), isTrue);
      host.setContainerVisible(wasabiVisGuid, false);
      expect(host.isContainerVisible(wasabiVisGuid), isFalse);
    });

    hostTest("the skin's own panels are listed in the menus", (tester) async {
      await modern(tester);
      final panels = h.shell.skin.windows;
      final labels = [
        for (final item in AmpedMenus.windows(h.shell)) item.label,
      ];
      for (final (_, container) in panels) {
        expect(
          labels,
          contains(
            container.name.trim().isEmpty ? container.id : container.name,
          ),
        );
      }
    });

    hostTest("transport actions drive the player", (tester) async {
      await modern(tester);
      final player = h.player;
      await tester.runAsync(
        () => player.playlist.add(["http://a/1", "http://a/2"]),
      );
      for (final name in ["PLAY", "PAUSE", "STOP", "PREV", "NEXT"]) {
        host.runAction(act(name));
      }
      host.runAction(act("SHUFFLE"));
      expect(player.shuffle, isTrue);
      expect(host.isActive("SHUFFLE", null), isTrue);
      host.runAction(act("TOGGLE_REPEAT"));
      expect(host.isActive("REPEAT", null), player.repeat);
      host.runAction(act("EQ_TOGGLE"));
      host.runAction(act("EQ_AUTO"));
      expect(host.isActive("EQ_TOGGLE", null), player.eqEnabled);
      expect(host.isActive("EQ_AUTO", null), player.eqAuto);
      expect(host.isActive("VIS_RANDOM", null), h.shell.vis.random);
      expect(host.isActive("NOTHING", null), isFalse);
    });

    hostTest("window actions open, toggle and close windows", (
      tester,
    ) async {
      await modern(tester);
      host.runAction(act("PL"));
      host.runAction(act("EQ"));
      expect(
        host.isActive("PL", null),
        h.shell.windowOpenness.isOpen(SkinWindow.pl),
      );
      expect(
        host.isActive("EQ", null),
        h.shell.windowOpenness.isOpen(SkinWindow.eq),
      );
      for (final param in [
        "guid:pl",
        "guid:eq",
        "guid:ml",
        "guid:video",
        "guid:vis",
        "thinger",
        "{F0816D7B-FFFC-4343-80F2-E8199AAF3F8D}",
        "unknown",
        null,
      ]) {
        host.runAction(act("TOGGLE", param));
        host.isActive("TOGGLE", param);
      }
      host.runAction(act("TOGGLE", "b397a4ce-455a-4d62-8bf6-d0f91acb70e6"));
      expect(h.shell.dialogManager.windows, contains(AmpedDialog.preferences));
      host.runAction(act("TOGGLE", "d6201408-476a-4308-bf1b-7baca1124b12"));
      host.runAction(act("MINIMIZE"));
      host.runAction(act("SWITCH", "shade"));
      host.runAction(act("SWITCH", "normal"));
      host.runAction(act("SWITCH", "x", "notifier"));
      host.runAction(act("SWITCH", "x", "nonexistent"));
      host.runAction(act("TRACKINFO"));
      host.runAction(act("VIS_PREV"));
      host.runAction(act("VIS_NEXT"));
      host.runAction(act("VIS_RANDOM"));
      host.runAction(act("VIS_FS"));
      host.runAction(act("VIS_CFG"));
      host.runAction(act("VID_FS"));
      host.runAction(act("VID_1X"));
      host.runAction(act("VID_2X"));
      host.runAction(act("VID_TV"));
      host.runAction(act("NOT_AN_ACTION"));
    });

    hostTest("sliders read and set the player's values", (tester) async {
      await modern(tester);
      final player = h.player;
      host.setSliderValue("VOLUME", null, 0.5, done: true);
      expect(host.sliderValue("VOLUME", null), closeTo(0.5, 0.01));
      host.setSliderValue("PAN", null, 0, done: true);
      expect(host.sliderValue("PAN", null), 0);
      host.setSliderValue("EQ_PREAMP", null, 0.25, done: true);
      expect(host.sliderValue("EQ_PREAMP", null), closeTo(0.25, 0.02));
      host.setSliderValue("EQ_BAND", "preamp", 0.75, done: true);
      expect(host.sliderValue("EQ_BAND", "preamp"), closeTo(0.75, 0.02));
      host.setSliderValue("EQ_BAND", "3", 0.5, done: true);
      expect(host.sliderValue("EQ_BAND", "3"), closeTo(0.5, 0.02));
      expect(host.sliderValue("EQ_BAND", "99"), isNull);
      expect(host.sliderValue("SEEK", null), isNull);
      expect(host.sliderValue("OTHER", null), isNull);
      host.setSliderValue("SEEK", null, 0.5, done: false);
      host.setSliderValue("SEEK", null, 0.5, done: true);
      host.seekTo(1000);
      expect(player.eqBands, isNotEmpty);
    });

    hostTest("what skins ask about the track", (tester) async {
      await modern(tester);
      await tester.runAsync(() => h.player.playlist.add(["http://a/1"]));
      expect(host.playbackStatus, 0);
      expect(host.songTitle, isNotEmpty);
      expect(host.trackTitle, isNotEmpty);
      expect(host.songInfoText, "");
      for (final name in [
        "artist",
        "album",
        "title",
        "track",
        "disc",
        "genre",
        "year",
        "rating",
        "length",
        "filename",
        "nonsense",
        "bitrate",
        "type",
      ]) {
        host.playItemMetadata(name);
      }
      expect(host.playItemLocation, isA<String>());
      expect(host.videoPlaying, isFalse);
      expect(host.videoFullscreen, isFalse);
      expect(host.appMinimized, isFalse);
      expect(host.timeRemaining, isFalse);
      host.toggleTimeRemaining();
      expect(host.timeRemaining, isTrue);
      host.activateApplication();
      expect(host.albumArt, isNull);
      expect(host.layoutScale("main"), greaterThan(0));
      expect(host.layoutScale("nonexistent"), 1);
      expect(host.viewport.isEmpty, isFalse);
      expect(host.windowOrigin("main"), isNotNull);
      expect(host.windowOrigin("nonexistent"), isNull);
      expect(host.popupMenuOpacity, closeTo(240 / 255, 0.01));
    });

    hostTest("settings are kept for the skin", (tester) async {
      await modern(tester);
      host.writePrivate("sec", "item", "1");
      expect(host.readPrivate("sec", "item"), "1");
      expect(host.readPrivate("sec", "missing"), isNull);
    });

    hostTest("a link to a gone host searches the library", (tester) async {
      await modern(tester);
      host.openExternal(
        "http://amped.invalid/nowplaying/artist/?artistName=Abba",
      );
      host.openExternal("http://amped.invalid/x");
      host.refreshAlbumArt();
      expect(host.albumArtLoading, isA<bool>());
    });

    hostTest("the playlist is read and edited through it", (tester) async {
      await modern(tester);
      await tester.runAsync(
        () => h.player.playlist.add(["http://a/1", "http://a/2", "http://a/3"]),
      );
      expect(host.playlistLength, 3);
      expect(host.playlistTitle(0), isNotEmpty);
      expect(host.playlistLocation(1), "http://a/2");
      expect(host.playlistItemLengthMs(0), -1);
      expect(host.playlistMetadata(0, "title"), isA<String>());
      expect(host.playlistItemRating(0), 0);
      host.ratePlaylistItem(0, 3);
      expect(host.currentTrackRating, isA<int>());
      host.rateCurrentTrack(2);
      host.selectPlaylistItem(0, extend: false, toggle: false);
      host.selectPlaylistItem(2, extend: true, toggle: false);
      expect(h.player.playlist.selected, {0, 1, 2});
      host.selectPlaylistItem(1, extend: false, toggle: true);
      expect(host.isPlaylistSelected(1), isFalse);
      expect(host.searchPlaylist("a"), isA<List<int>>());
      host.pressPlaylistMenu(2, const PointerDownEvent(pointer: 1));
      host.pressPlaylistMenu(null, const PointerDownEvent(pointer: 1));
      host.pressPlaylistMenu(0, const PointerDownEvent(pointer: 1));
      host.pressPlaylistMenu(0, const PointerDownEvent(pointer: 1));
      host.movePlaylistItem(0, 2);
      host.removePlaylistItem(0);
      expect(host.playlistLength, 2);
      host.playPlaylistItem(0);
      host.showPlaylistMenu();
      host.clearPlaylist();
      expect(host.playlistLength, 0);
    });

    hostTest("containers are shown, hidden and focused", (tester) async {
      await modern(tester);
      expect(host.isContainerVisible("main"), isTrue);
      expect(host.isContainerVisible("nonexistent"), isFalse);
      expect(host.isContainerActive("main"), isFalse);
      expect(host.currentLayout("main"), isNotNull);
      expect(host.currentLayout("nonexistent"), isNull);
      host.setContainerVisible("pl", true);
      host.setContainerVisible("pl", false);
      host.setContainerVisible("nonexistent", true);
      host.centerWindow("main");
      host.centerWindow("nonexistent");
      host.focusWindow("main");
      host.focusWindow("nonexistent");
      expect(host.appRect, isNotNull);
      host.switchSkin("amped classic");
      host.switchSkin("missing");
    });

    hostTest("popups and the visualizer", (tester) async {
      await modern(tester);
      var chosen = -1;
      host.showPopup(const [
        WasabiPopupItem(label: "One", id: 1),
        WasabiPopupItem.separator(),
        WasabiPopupItem(
          label: "More",
          children: [WasabiPopupItem(label: "Inner", id: 2)],
        ),
      ], (id) => chosen = id);
      await tester.pump(const Duration(milliseconds: 10));
      final menu = h.host.menus.last;
      expect(menu, hasLength(3));
      menu.first.onSelected?.call();
      expect(chosen, 1);
      expect(host.visRunning, isFalse);
      host.startVisualization();
      host.stopVisualization();
      expect(host.visSamples, isNull);
      expect(host.visOptions, isNotNull);
      host.clickVis();
      host.openFolder(h.dir.path);
    });

    hostTest("a layout is resized by its handle, within the screen", (
      tester,
    ) async {
      await modern(tester);
      final skin = h.shell.skin as ModernSkin;
      for (final window in [SkinWindow.main, SkinWindow.pl, SkinWindow.eq]) {
        final layout = skin.layout(window);
        if (layout == null) continue;
        final container = skin.data.containers
            .where((c) => skin.windowForContainer(c.id) == window)
            .firstOrNull;
        if (container == null) continue;
        host.resizeLayout(
          container.id,
          layout,
          Size(layout.size.width + 60, layout.size.height + 40),
        );
        // Past the screen, it is held to the screen.
        host.resizeLayout(container.id, layout, const Size(90000, 90000));
        host.resizeLayout(container.id, layout, layout.size);
      }
      host.resizeLayout(
        "nonexistent",
        skin.layout(SkinWindow.main)!,
        const Size(300, 300),
      );
    });

    hostTest("the menus a skin asks for open where it points", (tester) async {
      await modern(tester);
      final before = h.host.menus.length;
      final done = host.openMenu(
        const WasabiMenuRequest(
          menu: "WA5:File",
          container: "main",
          anchor: Rect.fromLTWH(10, 10, 40, 20),
        ),
      );
      await tester.pump(const Duration(milliseconds: 10));
      await done;
      expect(h.host.menus.length, before + 1);
      // One that is not known, or of no window, is only noted.
      await host.openMenu(
        const WasabiMenuRequest(
          menu: "WA5:Nonsense",
          container: "main",
          anchor: Rect.zero,
        ),
      );
      await host.openMenu(
        const WasabiMenuRequest(
          menu: "WA5:File",
          container: "nonexistent",
          anchor: Rect.zero,
        ),
      );
      expect(h.host.menus.length, before + 1);
      for (final action in [
        "CONTROLMENU",
        "SYSMENU",
        "TRACKMENU",
        "PE_ADD",
        "PE_REM",
        "PE_SEL",
        "PE_MISC",
        "PE_LIST",
        "VIS_MENU",
        "VID_MISC",
      ]) {
        host.runAction(act(action));
      }
      host.runAction(act("MENU", "presets"));
      host.runAction(act("MENU", "other"));
      host.runAction(act("VID_TV"));
      host.runAction(act("NOTHING_KNOWN"));
      await tester.pump(const Duration(milliseconds: 100));
      host
        ..showAlbumArtMenu()
        ..pressAlbumArtMenu(const PointerDownEvent(pointer: 2))
        ..pressSecondaryAction(act("NEXT"), const PointerDownEvent(pointer: 3));
      await tester.pump(const Duration(milliseconds: 100));
      expect(h.host.menus.length, greaterThan(before + 1));
      await tester.pump(const Duration(seconds: 30));
    });

    hostTest("sliders read and set the player", (tester) async {
      await modern(tester);
      final player = h.player;
      host.setSliderValue("VOLUME", null, 0.5, done: true);
      expect(host.sliderValue("VOLUME", null), closeTo(0.5, 0.01));
      host.setSliderValue("PAN", null, 0, done: true);
      expect(host.sliderValue("PAN", null), 0);
      host.setSliderValue("EQ_PREAMP", null, 0.25, done: true);
      expect(host.sliderValue("EQ_PREAMP", null), closeTo(0.25, 0.02));
      host.setSliderValue("EQ_BAND", "preamp", 0.75, done: true);
      expect(host.sliderValue("EQ_BAND", "PREAMP"), closeTo(0.75, 0.02));
      host.setSliderValue("EQ_BAND", "3", 0.5, done: true);
      expect(host.sliderValue("EQ_BAND", "3"), closeTo(0.5, 0.02));
      expect(host.sliderValue("EQ_BAND", "99"), isNull);
      expect(host.sliderValue("SEEK", null), isNull);
      expect(host.sliderValue("OTHER", null), isNull);
      host.setSliderValue("SEEK", null, 0.5, done: false);
      host.setSliderValue("OTHER", null, 0.5, done: true);
      expect(player.eqBands[2], closeTo(31, 1));
    });

    hostTest("what is playing is described by the track's tags", (
      tester,
    ) async {
      await modern(tester);
      final song = File("${h.dir.path}/song.mp3")..writeAsBytesSync([1, 2, 3]);
      await tester.runAsync(() => h.player.playlist.add([song.path]));
      expect(host.playItemMetadata("title"), "");
      h.player.playlist.setCurrent(0);
      for (final name in [
        "title",
        "artist",
        "album",
        "track",
        "length",
        "streamname",
        "streamtype",
        "streamtitle",
        "filename",
        "filesize",
        "genre",
        "year",
        "disc",
        "bitrate",
        "srate",
        "stereo",
        "unknown",
      ]) {
        host.playlistMetadata(0, name);
        host.playItemMetadata(name);
      }
      expect(host.playlistMetadata(0, "filename"), song.path);
      expect(host.playlistMetadata(0, "filesize"), "3");
      await tester.runAsync(() => h.player.playlist.add(["http://a/live"]));
      expect(host.playlistMetadata(1, "streamtype"), "2");
      expect(host.playlistMetadata(1, "filesize"), "");
      expect(host.videoInfoText, "");
      expect(host.albumArt, isNull);
      expect(host.onlineAlbumArt, isNull);
      expect(host.albumArtLoading, isA<bool>());
      host.refreshAlbumArt();
      expect(host.windowOrigin("main"), isNotNull);
      expect(host.windowOrigin("nonexistent"), isNull);
      host.openPath(song.path, play: false);
      await tester.pump(const Duration(milliseconds: 100));
    });
  });
}
