import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support/fakes.dart";

void main() {
  late FakeHost host;

  Future<void> pump(
    WidgetTester tester, {
    int tracks = 30,
    Size size = const Size(275, 232),
    bool handheld = false,
    bool shade = false,
  }) async {
    await tester.runAsync(() async {
      host = await makeHost(
        titles: [for (var i = 0; i < tracks; i++) "Song $i"],
      );
    });
    host.base = host.full = shade ? Size(size.width, 14) : size;
    host.player.plShade = shade;
    Widget child = ListenableBuilder(
      listenable: host,
      builder: (_, _) => PlWindow(host: host),
    );
    if (handheld) child = ClassicHandheld(child: child);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: SkinButtonScope(child: child),
          ),
        ),
      ),
    );
  }

  /// The window position of the middle of list row [row] (unscrolled).
  Offset rowAt(int row) => Offset(100, 20 + 2 + 13.0 * row + 6);

  Future<void> click(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 20));
  }

  group("list", () {
    testWidgets("clicking a row selects it", (tester) async {
      await pump(tester);
      await click(tester, rowAt(2));
      expect(host.playlist.selected, {2});
    });

    testWidgets("shift extends and control toggles", (tester) async {
      await pump(tester);
      await click(tester, rowAt(2));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await click(tester, rowAt(5));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(host.playlist.selected, {2, 3, 4, 5});
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await click(tester, rowAt(3));
      await click(tester, rowAt(8));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(host.playlist.selected, {2, 4, 5, 8});
    });

    List<String> titles() => [
      for (final entry in host.playlist.entries) entry.title,
    ];

    Future<TestGesture> press(WidgetTester tester, Offset at) =>
        tester.startGesture(at, kind: PointerDeviceKind.mouse);

    testWidgets("dragging a row moves it", (tester) async {
      await pump(tester, tracks: 5);
      final gesture = await press(tester, rowAt(1));
      await gesture.moveTo(rowAt(3));
      await gesture.up();
      await tester.pump();
      expect(titles(), ["Song 0", "Song 2", "Song 3", "Song 1", "Song 4"]);
      expect(host.playlist.selected, {3});
    });

    testWidgets("dragging a picked row moves the whole selection", (
      tester,
    ) async {
      await pump(tester, tracks: 5);
      host.playlist.select({0, 1});
      final gesture = await press(tester, rowAt(1));
      await gesture.moveTo(rowAt(3));
      await gesture.up();
      await tester.pump();
      expect(titles(), ["Song 2", "Song 3", "Song 0", "Song 1", "Song 4"]);
      expect(host.playlist.selected, {2, 3});
    });

    testWidgets("a drag past an end waits there for the pointer", (
      tester,
    ) async {
      await pump(tester, tracks: 5);
      host.playlist.select({1, 2});
      final gesture = await press(tester, rowAt(2));
      await gesture.moveTo(rowAt(0));
      expect(host.playlist.selected, {0, 1});
      await gesture.moveTo(rowAt(2));
      expect(host.playlist.selected, {1, 2});
      await gesture.up();
      await tester.pump();
    });

    testWidgets("clicking one of several picked rows picks it alone", (
      tester,
    ) async {
      await pump(tester, tracks: 5);
      host.playlist.select({0, 1, 2});
      await click(tester, rowAt(1));
      expect(host.playlist.selected, {1});
    });

    testWidgets("a drag held below the list scrolls it along", (tester) async {
      await pump(tester);
      final gesture = await press(tester, rowAt(1));
      await gesture.moveTo(const Offset(100, 225));
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pump();
      expect(titles().indexOf("Song 1"), greaterThan(20));
    });

    testWidgets("a double click plays the row", (tester) async {
      await pump(tester);
      await click(tester, rowAt(4));
      await click(tester, rowAt(4));
      expect(host.player.calls, ["playIndex 4"]);
    });

    testWidgets("clicking below the last row clears the selection", (
      tester,
    ) async {
      await pump(tester, tracks: 3);
      await click(tester, rowAt(1));
      await click(tester, rowAt(8));
      expect(host.playlist.selected, isEmpty);
    });

    testWidgets("a right click selects the row and opens the menu", (
      tester,
    ) async {
      await pump(tester);
      final gesture = await tester.startGesture(
        rowAt(3),
        buttons: kSecondaryButton,
      );
      await gesture.up();
      await tester.pump();
      expect(host.playlist.selected, {3});
      expect(host.menus, [ClassicMenu.playlistContext]);
      // Control-right-click toggles and below the rows clears.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      final again = await tester.startGesture(
        rowAt(5),
        buttons: kSecondaryButton,
      );
      await again.up();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(host.playlist.selected, {3, 5});
      final onSelected = await tester.startGesture(
        rowAt(5),
        buttons: kSecondaryButton,
      );
      await onSelected.up();
      await tester.pump();
      expect(host.playlist.selected, {3, 5});
    });

    testWidgets("the wheel scrolls two rows a notch", (tester) async {
      await pump(tester);
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(rowAt(1)));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 50)));
      await tester.pump();
      // Row 0 is now "Song 2": clicking the first row selects index 2.
      await click(tester, rowAt(0));
      expect(host.playlist.selected, {2});
    });

    testWidgets("trackpad scrolling moves a row per row height", (
      tester,
    ) async {
      await pump(tester);
      final pointer = TestPointer(1, PointerDeviceKind.trackpad);
      await tester.sendEventToBinding(pointer.hover(rowAt(1)));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 26)));
      await tester.pump();
      await click(tester, rowAt(0));
      expect(host.playlist.selected, {2});
      final pan = TestPointer(2, PointerDeviceKind.trackpad);
      await tester.sendEventToBinding(pan.panZoomStart(rowAt(1)));
      await tester.sendEventToBinding(
        pan.panZoomUpdate(rowAt(1), pan: const Offset(0, -26)),
      );
      await tester.sendEventToBinding(pan.panZoomEnd());
      await tester.pump();
      await click(tester, rowAt(0));
      expect(host.playlist.selected, {4});
    });

    testWidgets("dragging the scrollbar scrolls the list", (tester) async {
      await pump(tester);
      final gesture = await tester.startGesture(const Offset(264, 40));
      await gesture.moveTo(const Offset(264, 150));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      await click(tester, rowAt(0));
      expect(host.playlist.selected.single, greaterThan(5));
    });

    testWidgets("the playing track is centered when it changes", (
      tester,
    ) async {
      await pump(tester);
      host.playlist.current = 20;
      host.changed();
      await tester.pump();
      await click(tester, rowAt(6));
      expect(host.playlist.selected, {20});
    });

    testWidgets("keyboard navigation moves the cursor and scrolls", (
      tester,
    ) async {
      await pump(tester);
      final nav = host.playlistNavigator!;
      nav.moveCursor(1, extend: false);
      expect(host.playlist.selected, {1});
      nav.moveCursor(3, extend: true);
      expect(host.playlist.selected, {1, 2, 3, 4});
      nav.cursorTo(100, extend: false);
      await tester.pump();
      expect(host.playlist.selected, {29});
      nav.cursorTo(0, extend: false);
      await tester.pump();
      nav.page(1);
      await tester.pump();
      await click(tester, rowAt(0));
      expect(host.playlist.selected.single, greaterThan(5));
    });

    testWidgets("navigation does nothing on an empty playlist", (
      tester,
    ) async {
      await pump(tester, tracks: 0);
      host.playlistNavigator!
        ..moveCursor(1, extend: false)
        ..cursorTo(3, extend: false);
      expect(host.playlist.calls, isEmpty);
    });

    testWidgets("the navigator is released when the window goes", (
      tester,
    ) async {
      await pump(tester);
      expect(host.playlistNavigator, isNotNull);
      await tester.pumpWidget(const SizedBox());
      expect(host.playlistNavigator, isNull);
    });
  });

  group("bottom bar", () {
    testWidgets("the time display toggles remaining time", (tester) async {
      await pump(tester);
      await click(tester, const Offset(275 - 87 + 10, 232 - 18 + 4));
      expect(host.player.calls, ["timeRemaining"]);
    });

    testWidgets("shows elapsed and remaining time and adding counts", (
      tester,
    ) async {
      await pump(tester);
      host.player
        ..elapsedSec = 61
        ..durationSec = 200
        ..timeRemaining = true;
      host.playlist.selected = {0, 1};
      host.changed();
      await tester.pump();
      host.playlist.addingCount = 12;
      host.changed();
      await tester.pump();
      host.playlist.addingCount = null;
      host.playlist.entries = [
        FakeEntry("no length", duration: null),
        FakeEntry("long", duration: const Duration(hours: 2)),
      ];
      host.playlist.selected = {0, 1};
      host.changed();
      await tester.pump();
      expect(find.byType(PlWindow), findsOneWidget);
    });

    testWidgets("the mini transport buttons act", (tester) async {
      await pump(tester);
      const left = 275 - 144.0;
      const y = 232 - 15 + 4.0;
      for (final x in [3.0, 12.0, 22.0, 31.0, 40.0, 50.0]) {
        await click(tester, Offset(left + x, y));
      }
      expect(host.player.calls, [
        "prev",
        "togglePlay",
        "pause",
        "stop",
        "next",
      ]);
      expect(host.calls, ["openFiles"]);
    });

    testWidgets("title buttons shade and close", (tester) async {
      await pump(tester);
      await click(tester, const Offset(275 - 20 + 4, 7));
      await click(tester, const Offset(275 - 11 + 4, 7));
      expect(host.player.calls, ["plShade"]);
      expect(host.calls, ["setOpen pl false"]);
    });

    testWidgets("dragging the corner resizes the window", (tester) async {
      await pump(tester);
      host.cursorPosition = const Offset(270, 228);
      final gesture = await tester.startGesture(const Offset(270, 228));
      host.cursorPosition = const Offset(320, 300);
      await gesture.moveTo(const Offset(272, 230));
      await tester.pump();
      await gesture.up();
      expect(host.calls.single, startsWith("resize pl"));
    });

    testWidgets("a wide editor shows the mini visualization", (tester) async {
      await pump(tester, size: const Size(400, 232));
      host.base = host.full = const Size(400, 232);
      host.player.playing = true;
      host.changed();
      await tester.pump();
      const at = Offset(400 - 150 - 75 + 30, 232 - 26 + 8);
      await click(tester, at);
      expect(host.calls, ["clickVis"]);
      final right = await tester.startGesture(at, buttons: kSecondaryButton);
      await right.up();
      await tester.pump();
      expect(host.menus.last, ClassicMenu.visualization);
    });
  });

  group("popup buttons", () {
    // Presses a button at window x [left], opens the column, and picks the
    // option [steps] rows above it.
    Future<void> choose(WidgetTester tester, double left, int steps) async {
      const y = 232 - 30 + 9.0;
      final down = await tester.startGesture(Offset(left + 11, y));
      await down.moveTo(Offset(left + 11, y - 18.0 * steps));
      await down.up();
      await tester.pump();
    }

    testWidgets("add: files, folder and URL", (tester) async {
      await pump(tester);
      await choose(tester, 14, 0);
      await tester.tapAt(const Offset(14 + 11, 232 - 30 + 9)); // sticky pick
      await tester.pump();
      await choose(tester, 14, 1);
      await choose(tester, 14, 2);
      expect(host.calls, ["addFiles", "addFolder", "addUrl"]);
    });

    testWidgets("remove: selected, crop, clear and the misc menu", (
      tester,
    ) async {
      await pump(tester);
      await choose(tester, 43, 1);
      await choose(tester, 43, 2);
      await choose(tester, 43, 3);
      expect(host.playlist.calls, ["crop", "clear"]);
      expect(host.menus, [ClassicMenu.playlistRemoveMisc]);
    });

    testWidgets("select: all, none and invert", (tester) async {
      await pump(tester);
      await choose(tester, 72, 0);
      await tester.tapAt(const Offset(72 + 11, 232 - 30 + 9));
      await tester.pump();
      await choose(tester, 72, 1);
      await choose(tester, 72, 2);
      expect(host.playlist.calls, ["selectAll", "selectNone", "invert"]);
    });

    testWidgets("misc: opens the sort, info and options menus", (
      tester,
    ) async {
      await pump(tester);
      await choose(tester, 101, 1);
      await choose(tester, 101, 2);
      expect(host.menus, [
        ClassicMenu.playlistFileInfo,
        ClassicMenu.playlistSort,
      ]);
    });

    testWidgets("list: load and save", (tester) async {
      await pump(tester);
      await choose(tester, 275 - 44, 1);
      await choose(tester, 275 - 44, 2);
      expect(host.calls, ["saveList"]);
      expect(host.playlist.calls, ["clear"]);
    });

    testWidgets("a right click opens the button's full menu", (tester) async {
      await pump(tester);
      final right = await tester.startGesture(
        const Offset(14 + 11, 232 - 30 + 9),
        buttons: kSecondaryButton,
      );
      await right.up();
      await tester.pump();
      expect(host.menus, [ClassicMenu.playlistAdd]);
    });
  });

  group("windowshade", () {
    testWidgets("shows the current song and the buttons work", (tester) async {
      await pump(tester, shade: true);
      host.playlist.current = 2;
      host.changed();
      await tester.pump();
      await click(tester, const Offset(275 - 20 + 4, 7));
      await click(tester, const Offset(275 - 11 + 4, 7));
      expect(host.player.calls, ["plShade"]);
      expect(host.calls, ["setOpen pl false"]);
    });

    testWidgets("the wheel changes track", (tester) async {
      await pump(tester, shade: true);
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(const Offset(100, 7)));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 50)));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -50)));
      await tester.pump();
      expect(host.player.calls, ["next", "prev"]);
    });

    testWidgets("an empty playlist and a long title draw", (tester) async {
      await pump(tester, shade: true, tracks: 0);
      expect(find.byType(PlWindow), findsOneWidget);
      host.playlist.entries = [
        FakeEntry("A really long song title that has to be cut with dots"),
      ];
      host.playlist.current = 0;
      host.changed();
      await tester.pump();
      expect(find.byType(PlWindow), findsOneWidget);
    });

    testWidgets("dragging the strip resizes the width", (tester) async {
      await pump(tester, shade: true);
      host.cursorPosition = const Offset(250, 8);
      final gesture = await tester.startGesture(const Offset(275 - 25, 8));
      host.cursorPosition = const Offset(300, 8);
      await gesture.moveTo(const Offset(255, 8));
      await tester.pump();
      await gesture.up();
      expect(host.calls.single, startsWith("resize pl"));
    });
  });

  group("handheld", () {
    testWidgets("a tap selects and a double tap plays", (tester) async {
      await pump(tester, handheld: true);
      await click(tester, rowAt(2));
      expect(host.playlist.selected, {2});
      await click(tester, rowAt(2));
      expect(host.player.calls, ["playIndex 2"]);
    });

    testWidgets("a long press starts selecting; taps then toggle rows", (
      tester,
    ) async {
      await pump(tester, handheld: true);
      await tester.longPressAt(rowAt(1));
      await tester.pump();
      expect(host.playlist.selected, {1});
      await click(tester, rowAt(3));
      expect(host.playlist.selected, {1, 3});
      await click(tester, rowAt(3));
      expect(host.playlist.selected, {1});
      // Held on an unpicked row toggles it; on a picked row opens the menu.
      await tester.longPressAt(rowAt(4));
      await tester.pump();
      expect(host.playlist.selected, {1, 4});
      await tester.longPressAt(rowAt(4));
      await tester.pump();
      expect(host.menus, [ClassicMenu.playlistContext]);
      // Unpicking the last row ends selecting.
      await click(tester, rowAt(1));
      await click(tester, rowAt(4));
      expect(host.playlist.selected, isEmpty);
    });

    testWidgets("a long press below the rows does nothing", (tester) async {
      await pump(tester, handheld: true, tracks: 2);
      await tester.longPressAt(rowAt(6));
      await tester.pump();
      expect(host.playlist.selected, isEmpty);
    });

    testWidgets("dragging scrolls and a fling coasts", (tester) async {
      await pump(tester, handheld: true);
      await tester.fling(
        find.byKey(const ValueKey("playlist-touch-list")),
        const Offset(0, -80),
        1500,
      );
      await tester.pumpAndSettle();
      await click(tester, rowAt(0));
      await click(tester, rowAt(0));
      expect(host.player.calls.single, isNot("playIndex 0"));
    });
  });

  group("SkinScrollbar", () {
    Future<ScrollController> pumpScrollbar(
      WidgetTester tester, {
      Axis axis = Axis.vertical,
    }) async {
      late ClassicSkinData skin;
      await tester.runAsync(() async => skin = await loadBaseSkin());
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final vertical = axis == Axis.vertical;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: vertical ? 40 : 100,
              height: vertical ? 100 : 40,
              child: Flex(
                direction: vertical ? Axis.horizontal : Axis.vertical,
                children: [
                  Expanded(
                    child: ListView(
                      controller: controller,
                      scrollDirection: axis,
                      children: [
                        SizedBox(
                          width: vertical ? 30 : 1000,
                          height: vertical ? 1000 : 30,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: vertical ? 8 : null,
                    height: vertical ? null : 8,
                    child: SkinScrollbar(
                      skin: skin,
                      controller: controller,
                      axis: axis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return controller;
    }

    testWidgets("pressing below the thumb pages down, above pages up", (
      tester,
    ) async {
      final controller = await pumpScrollbar(tester);
      expect(controller.offset, 0);
      await tester.tapAt(const Offset(36, 80));
      await tester.pump();
      expect(controller.offset, greaterThan(0));
      final paged = controller.offset;
      await tester.tapAt(const Offset(36, 90));
      await tester.pump();
      expect(controller.offset, greaterThan(paged));
      controller.jumpTo(500);
      await tester.pump();
      await tester.tapAt(const Offset(36, 2));
      await tester.pump();
      expect(controller.offset, lessThan(500));
    });

    testWidgets("dragging the thumb scrolls proportionally", (tester) async {
      final controller = await pumpScrollbar(tester);
      final gesture = await tester.startGesture(const Offset(36, 5));
      await gesture.moveTo(const Offset(36, 60));
      await tester.pump();
      expect(controller.offset, greaterThan(0));
      await gesture.up();
      await tester.pump();
    });

    testWidgets("works sideways too", (tester) async {
      final controller = await pumpScrollbar(tester, axis: Axis.horizontal);
      await tester.tapAt(const Offset(60, 36));
      await tester.pump();
      expect(controller.offset, greaterThan(0));
      final gesture = await tester.startGesture(const Offset(2, 36));
      await gesture.moveTo(const Offset(40, 36));
      await gesture.up();
      await tester.pump();
    });
  });
}
