import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support/fakes.dart";

void main() {
  late FakeHost host;

  Future<void> pumpAgain(
    WidgetTester tester, {
    bool handheld = false,
    bool active = true,
  }) async {
    Widget child = ListenableBuilder(
      listenable: host,
      builder: (_, _) => MainWindowView(host: host),
    );
    if (handheld) child = ClassicHandheld(child: child);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: WindowActivity(
          active: active,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 275,
              height: 116,
              child: SkinButtonScope(child: child),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> pump(
    WidgetTester tester, {
    bool handheld = false,
    bool active = true,
  }) async {
    await tester.runAsync(() async => host = await makeHost(titles: ["a"]));
    await pumpAgain(tester, handheld: handheld, active: active);
  }

  Future<void> tap(WidgetTester tester, double x, double y) async {
    await tester.tapAt(Offset(x, y));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets("transport buttons call the player", (tester) async {
    await pump(tester);
    await tap(tester, 25, 95); // previous
    await tap(tester, 48, 95); // play
    await tap(tester, 71, 95); // pause
    await tap(tester, 94, 95); // stop
    await tap(tester, 117, 95); // next
    expect(host.player.calls, ["prev", "togglePlay", "pause", "stop", "next"]);
  });

  testWidgets("eject opens files, folders or a URL by modifier", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, 147, 96);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tap(tester, 147, 96);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tap(tester, 147, 96);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(host.calls, ["openFiles", "openFolder", "openUrl"]);
  });

  testWidgets("shuffle, repeat, EQ, playlist and logo buttons", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, 185, 96);
    await tap(tester, 222, 96);
    await tap(tester, 230, 63);
    await tap(tester, 253, 63);
    await tap(tester, 259, 98);
    expect(host.player.calls, ["shuffle", "repeat"]);
    expect(host.calls, ["toggle eq", "toggle pl", "about"]);
  });

  testWidgets("shows the lit toggles", (tester) async {
    await pump(tester);
    host.player
      ..shuffle = true
      ..repeat = true
      ..eqOpen = true
      ..plOpen = true
      ..playing = true
      ..playIcon = 1
      ..bitrate = 128
      ..mixrate = 44
      ..elapsedSec = 75
      ..durationSec = 200
      ..title = "Some Song";
    host.changed();
    await tester.pump();
    host.player
      ..playIcon = 2
      ..bitrate = 320000
      ..timeRemaining = true;
    host.changed();
    await tester.pump();
    host.player.bitrate = 1280;
    host.changed();
    await tester.pump();
    host.player.bitrate = 50000;
    host.changed();
    await tester.pump();
    expect(find.byType(MainWindowView), findsOneWidget);
  });

  testWidgets("the time display toggles remaining time", (tester) async {
    await pump(tester);
    await tap(tester, 70, 32);
    expect(host.player.calls, ["timeRemaining"]);
  });

  testWidgets("title bar buttons act", (tester) async {
    await pump(tester);
    await tap(tester, 10, 7);
    await tap(tester, 248, 7);
    await tap(tester, 258, 7);
    await tap(tester, 268, 7);
    expect(host.menus, [ClassicMenu.main]);
    expect(host.calls, ["minimize", "closeMain"]);
    expect(host.player.calls, ["windowShade"]);
  });

  testWidgets("shift-close closes only the main window", (tester) async {
    await pump(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tap(tester, 268, 7);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(host.calls, ["setOpen main false"]);
  });

  testWidgets("clutterbar buttons open menus and toggle modes", (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, 14, 27); // options
    await tap(tester, 14, 36); // on top
    await tap(tester, 14, 43); // file info
    await tap(tester, 14, 51); // double size
    await tap(tester, 14, 58); // visualization
    expect(host.menus, [ClassicMenu.options, ClassicMenu.visualization]);
    expect(host.player.calls, ["alwaysOnTop", "setUiScale 2.0"]);
  });

  testWidgets("pressing a clutterbar item shows its help text", (
    tester,
  ) async {
    await pump(tester);
    final gesture = await tester.startGesture(const Offset(14, 36));
    await tester.pump();
    expect(host.songTitleOverride.value, "Enable Always-On-Top");
    await gesture.up();
    await tester.pump();
    expect(host.songTitleOverride.value, isNull);
  });

  testWidgets("clutterbar help reflects the latched state", (tester) async {
    await pump(tester);
    host.player
      ..alwaysOnTop = true
      ..uiScale = 2;
    host.changed();
    await tester.pump();
    final gesture = await tester.startGesture(const Offset(14, 51));
    await tester.pump();
    expect(host.songTitleOverride.value, "Disable Doublesize Mode");
    await gesture.up();
    await tester.pump();
    // Releasing the press that showed the help also toggled it back.
    expect(host.player.calls, ["setUiScale 1.0"]);
  });

  testWidgets("dragging the volume slider sets the volume", (tester) async {
    await pump(tester);
    final gesture = await tester.startGesture(const Offset(110, 64));
    await gesture.moveTo(const Offset(150, 64));
    await tester.pump();
    expect(host.player.calls.last, startsWith("setVolume"));
    expect(host.songTitleOverride.value, startsWith("Volume: "));
    await gesture.up();
    await tester.pump();
    expect(host.songTitleOverride.value, isNull);
    expect(host.player.volume, greaterThan(128));
  });

  testWidgets("the speed slider picks a speed and resets on double tap", (
    tester,
  ) async {
    await pump(tester);
    final gesture = await tester.startGesture(const Offset(190, 64));
    await gesture.moveTo(const Offset(215, 64));
    await tester.pump();
    expect(host.songTitleOverride.value, startsWith("Speed: "));
    await gesture.up();
    await tester.pump();
    expect(host.player.calls.any((c) => c.startsWith("setSpeed")), isTrue);
    host.player.calls.clear();
    await tester.tapAt(const Offset(190, 64));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(190, 64));
    await tester.pump(const Duration(seconds: 1));
    expect(host.player.calls, contains("setSpeed 1.0"));
  });

  testWidgets("the seek bar is inert until playing, then seeks", (
    tester,
  ) async {
    await pump(tester);
    final stopped = await tester.startGesture(const Offset(100, 77));
    await stopped.up();
    await tester.pump();
    expect(host.player.calls, isEmpty);

    host.player
      ..playing = true
      ..durationSec = 120;
    host.changed();
    await tester.pump();
    final gesture = await tester.startGesture(const Offset(40, 77));
    await gesture.moveTo(const Offset(120, 77));
    await tester.pump();
    expect(host.songTitleOverride.value, startsWith("Seek to: "));
    await gesture.up();
    await tester.pump();
    expect(host.player.calls.last, startsWith("setSeek"));
    expect(host.songTitleOverride.value, isNull);
  });

  testWidgets("a double tap on the title opens file info", (tester) async {
    await pump(tester);
    await tester.tapAt(const Offset(150, 31));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(const Offset(150, 31));
    await tester.pump(const Duration(milliseconds: 400));
    expect(host.calls, ["fileInfo"]);
  });

  testWidgets("a long title scrolls", (tester) async {
    await pump(tester);
    host.player.title = "A very long song title that does not fit the field";
    host.changed();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    host.player.title = "Short";
    host.changed();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(MainWindowView), findsOneWidget);
  });

  testWidgets("a status slides over the title and a click swaps them", (
    tester,
  ) async {
    await pump(tester);
    host.player.title = "Track one";
    host.songTitleOverride.value = "Volume: 50%";
    await tester.pump();
    // Track changes while a status shows: the track peeks in, then leaves.
    host.player.playlist.entries = [FakeEntry("b")];
    host.player.playing = true;
    host.changed();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pump(const Duration(milliseconds: 400));
    // A click swaps to the track and back.
    await tap(tester, 150, 31);
    await tester.pump(const Duration(milliseconds: 400));
    await tap(tester, 150, 31);
    await tester.pump(const Duration(milliseconds: 400));
    host.songTitleOverride.value = null;
    await tester.pump();
    expect(find.byType(MainWindowView), findsOneWidget);
  });

  testWidgets("clicking the visualization while playing cycles it", (
    tester,
  ) async {
    await pump(tester);
    host.player.playing = true;
    host.changed();
    await tester.pump();
    await tap(tester, 60, 50);
    expect(host.calls, ["clickVis"]);
  });

  group("windowshade", () {
    testWidgets("transport hit areas work", (tester) async {
      await pump(tester);
      host.player
        ..windowShade = true
        ..playing = true
        ..position = 100
        ..elapsedSec = 61;
      host.changed();
      await tester.pump();
      await tap(tester, 172, 7);
      await tap(tester, 181, 7);
      await tap(tester, 190, 7);
      await tap(tester, 199, 7);
      await tap(tester, 209, 7);
      await tap(tester, 220, 7);
      expect(host.player.calls, [
        "prev",
        "togglePlay",
        "pause",
        "stop",
        "next",
      ]);
      expect(host.calls, ["openFiles"]);
    });

    testWidgets("time toggles, position seeks, vis click cycles", (
      tester,
    ) async {
      await pump(tester, active: false);
      host.player
        ..windowShade = true
        ..paused = true
        ..position = 250
        ..timeRemaining = true
        ..durationSec = 100;
      host.changed();
      await tester.pump();
      await tap(tester, 140, 7);
      await tap(tester, 100, 7);
      final gesture = await tester.startGesture(const Offset(232, 8));
      await gesture.up();
      await tester.pump();
      expect(host.player.calls.first, "timeRemaining");
      expect(host.calls, ["clickVis"]);
      expect(host.player.calls.last, startsWith("setSeek"));
    });

    testWidgets("title buttons use the shade layout", (tester) async {
      await pump(tester);
      host.player.windowShade = true;
      host.changed();
      await tester.pump();
      await tap(tester, 10, 7);
      await tap(tester, 258, 7);
      expect(host.menus, [ClassicMenu.main]);
      expect(host.player.calls, ["windowShade"]);
    });
  });

  group("handheld", () {
    testWidgets("the menu and shade areas replace the title buttons", (
      tester,
    ) async {
      await pump(tester, handheld: true);
      expect(find.byKey(const ValueKey("hidden-minimize")), findsOneWidget);
      expect(find.byKey(const ValueKey("hidden-close")), findsOneWidget);
      await tap(tester, 10, 10);
      await tap(tester, 258, 7);
      expect(host.menus, [ClassicMenu.main]);
      expect(host.player.calls, ["windowShade"]);
    });

    testWidgets("a double tap on previous or next skips", (tester) async {
      await pump(tester, handheld: true);
      await tester.tapAt(const Offset(25, 95));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(25, 95));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tapAt(const Offset(117, 95));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(117, 95));
      await tester.pump(const Duration(milliseconds: 400));
      await tap(tester, 48, 95);
      expect(host.player.calls, ["seekBy -15", "seekBy 15", "togglePlay"]);
    });

    testWidgets("a single tap waits, then presses", (tester) async {
      await pump(tester, handheld: true);
      await tester.tapAt(const Offset(25, 95));
      await tester.pump(const Duration(milliseconds: 100));
      expect(host.player.calls, isEmpty);
      await tester.pump(const Duration(milliseconds: 400));
      expect(host.player.calls, ["prev"]);
    });

    testWidgets("the menu button has a semantic label from the app", (
      tester,
    ) async {
      await tester.runAsync(() async => host = await makeHost());
      final key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ClassicHandheld(
            child: ClassicMenuButtonAnchor(
              anchorKey: key,
              label: "Open menu",
              child: ClassicSpeedSliderAnchor(
                anchorKey: GlobalKey(),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 275,
                    height: 116,
                    child: SkinButtonScope(child: MainWindowView(host: host)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel("Open menu"), findsOneWidget);
      expect(key.currentContext, isNotNull);
    });

    testWidgets("shaded, the menu area is the strip's height", (
      tester,
    ) async {
      await pump(tester, handheld: true);
      host.player.windowShade = true;
      host.changed();
      await tester.pump();
      await tap(tester, 10, 5);
      expect(host.menus, [ClassicMenu.main]);
    });
  });
}
