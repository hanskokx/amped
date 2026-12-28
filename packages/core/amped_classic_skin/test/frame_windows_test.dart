import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "support/fakes.dart";

void main() {
  late FakeHost host;

  Future<void> pump(
    WidgetTester tester,
    Widget Function() window, {
    Size size = const Size(275, 232),
    bool handheld = false,
    bool active = true,
  }) async {
    await tester.runAsync(() async => host = await makeHost());
    host.base = host.full = size;
    Widget child = SkinButtonScope(child: window());
    if (handheld) child = ClassicHandheld(child: child);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: WindowActivity(
          active: active,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: child,
            ),
          ),
        ),
      ),
    );
    // The frame font decodes asynchronously.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }

  Future<void> click(WidgetTester tester, double x, double y) async {
    await tester.tapAt(Offset(x, y));
    await tester.pump(const Duration(milliseconds: 20));
  }

  group("VideoWindow", () {
    testWidgets("frames the picture and shows the status line", (
      tester,
    ) async {
      await pump(
        tester,
        () => VideoWindow(
          host: host,
          content: const Text("picture", key: ValueKey("picture")),
          title: "A film with a title",
          time: "1:02:03",
          badge: "FHD",
        ),
      );
      expect(find.byKey(const ValueKey("picture")), findsOneWidget);
      expect(find.text("A film with a title"), findsOneWidget);
      expect(find.text("1:02:03"), findsOneWidget);
      expect(find.text("FHD"), findsOneWidget);
    });

    testWidgets("without zoom buttons, TV and menu move up to fill in", (
      tester,
    ) async {
      final pressed = <String>[];
      await pump(
        tester,
        () => VideoWindow(
          host: host,
          content: const SizedBox(),
          zoomButtons: false,
          onFullscreen: () => pressed.add("full"),
          onTv: () => pressed.add("tv"),
          onMisc: () => pressed.add("misc"),
        ),
      );
      // Fullscreen, TV and menu side by side, 15 apart from 9.
      for (final x in [16.0, 31.0, 46.0, 76.0]) {
        await click(tester, x, 212);
      }
      expect(pressed, ["full", "tv", "misc"]);
    });

    testWidgets("the bare strip does not cover the title", (tester) async {
      await pump(
        tester,
        () => VideoWindow(
          host: host,
          content: const SizedBox(),
          zoomButtons: false,
          title: "Ab",
          time: "0:01",
        ),
      );
      expect(
        find.text("Ab").hitTestable(at: Alignment.centerLeft),
        findsOneWidget,
      );
    });

    testWidgets("omits the status line when it has nothing to say", (
      tester,
    ) async {
      await pump(
        tester,
        () => VideoWindow(host: host, content: const SizedBox()),
        active: false,
      );
      expect(find.byType(Text), findsNothing);
    });

    testWidgets("the buttons report what was asked", (tester) async {
      final asked = <String>[];
      await pump(
        tester,
        () => VideoWindow(
          host: host,
          content: const SizedBox(),
          onZoom: (zoom) => asked.add("zoom $zoom"),
          onFullscreen: () => asked.add("fullscreen"),
          onTv: () => asked.add("tv"),
          onMisc: () => asked.add("misc"),
        ),
      );
      const y = 232 - 29 + 9.0;
      for (var i = 0; i < 5; i++) {
        await click(tester, 9.0 + i * 15 + 7, y);
      }
      expect(asked, ["fullscreen", "zoom 1.0", "zoom 2.0", "tv", "misc"]);
    });

    testWidgets("zoom buttons do nothing without a handler", (tester) async {
      await pump(
        tester,
        () => VideoWindow(host: host, content: const SizedBox()),
      );
      await click(tester, 9.0 + 15 + 7, 232 - 29 + 9.0);
      expect(host.calls, isEmpty);
    });

    testWidgets("closes and resizes", (tester) async {
      await pump(
        tester,
        () => VideoWindow(host: host, content: const SizedBox()),
      );
      await click(tester, 275 - 11 + 4, 7);
      expect(host.calls, ["setOpen video false"]);
      host.calls.clear();
      host.cursorPosition = const Offset(260, 220);
      final gesture = await tester.startGesture(const Offset(260, 220));
      host.cursorPosition = const Offset(300, 260);
      await gesture.moveTo(const Offset(262, 222));
      await tester.pump();
      await gesture.up();
      expect(host.calls.single, startsWith("resize video"));
    });
  });

  group("embedded windows", () {
    testWidgets("the library frames its content and closes", (tester) async {
      await pump(
        tester,
        () => LibraryWindow(
          host: host,
          title: "Library",
          content: const Text("songs", key: ValueKey("songs")),
        ),
      );
      expect(find.byKey(const ValueKey("songs")), findsOneWidget);
      await click(tester, 275 - 11 + 4, 7);
      expect(host.calls, ["setOpen library false"]);
    });

    testWidgets("a handheld's frame has no resize grip", (tester) async {
      await pump(
        tester,
        () => LibraryWindow(
          host: host,
          title: "Library",
          content: const SizedBox(),
        ),
        handheld: true,
      );
      host.cursorPosition = const Offset(260, 220);
      final gesture = await tester.startGesture(const Offset(260, 220));
      await gesture.moveTo(const Offset(280, 240));
      await gesture.up();
      expect(host.calls, isEmpty);
    });

    testWidgets("the album art window can hide its controls", (tester) async {
      await pump(
        tester,
        () => AlbumArtWindow(
          host: host,
          title: "Album Art",
          content: const SizedBox(),
          showControls: false,
        ),
      );
      await click(tester, 275 - 11 + 4, 7);
      expect(host.calls, isEmpty);
    });

    testWidgets("the album art window closes", (tester) async {
      await pump(
        tester,
        () => AlbumArtWindow(
          host: host,
          title: "Album Art",
          content: const SizedBox(),
        ),
        active: false,
      );
      await click(tester, 275 - 11 + 4, 7);
      expect(host.calls, ["setOpen albumArt false"]);
    });
  });

  group("VisWindow", () {
    late List<String> pressed;

    Widget window({bool random = false}) => VisWindow(
      host: host,
      content: const SizedBox(),
      title: "Visualizer",
      labels: (
        previous: "Prev",
        next: "Next",
        random: "Random",
        fullscreen: "Full",
        options: "Opts",
      ),
      random: random,
      onPrevious: () => pressed.add("previous"),
      onNext: () => pressed.add("next"),
      onRandom: () => pressed.add("random"),
      onFullscreen: () => pressed.add("fullscreen"),
      onOptions: (at) => pressed.add("options ${at.dx.round()}"),
    );

    setUp(() => pressed = []);

    testWidgets("every button reports its press", (tester) async {
      await pump(tester, window, size: const Size(400, 232));
      host.cursorPosition = const Offset(42, 43);
      for (final label in ["Prev", "Next", "Random", "Full", "Opts"]) {
        await tester.tap(find.text(label));
        await tester.pump();
      }
      expect(pressed, [
        "previous",
        "next",
        "random",
        "fullscreen",
        "options 42",
      ]);
    });

    testWidgets("shrinks the buttons to fit on a handheld", (tester) async {
      await pump(
        tester,
        () => window(random: true),
        size: const Size(150, 232),
        handheld: true,
      );
      expect(find.byType(FittedBox), findsOneWidget);
      await tester.tap(find.text("Full"), warnIfMissed: false);
      expect(find.text("Random"), findsOneWidget);
    });
  });

  group("StripButton", () {
    Future<void> pumpButton(
      WidgetTester tester, {
      bool enabled = true,
      bool selected = false,
      VoidCallback? onPressed,
    }) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: StripFrame(
              child: StripButton(
                label: "Go",
                enabled: enabled,
                selected: selected,
                onPressed: onPressed ?? () {},
              ),
            ),
          ),
        ),
      );
    }

    testWidgets("presses, hovers and releases", (tester) async {
      var count = 0;
      await pumpButton(tester, onPressed: () => count++);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.text("Go")));
      await tester.pump();
      await mouse.down(tester.getCenter(find.text("Go")));
      await tester.pump();
      await mouse.up();
      await tester.pump();
      expect(count, 1);
      await mouse.moveTo(const Offset(1000, 1000));
      await tester.pump();
    });

    testWidgets("a disabled button ignores presses", (tester) async {
      var count = 0;
      await pumpButton(tester, enabled: false, onPressed: () => count++);
      await tester.tap(find.text("Go"));
      expect(count, 0);
    });

    testWidgets("a selected button is lit", (tester) async {
      await pumpButton(tester, selected: true);
      expect(find.text("Go"), findsOneWidget);
    });
  });

  group("SkinnedDialogFrame", () {
    testWidgets("close and title drag call back", (tester) async {
      final skin = (await tester.runAsync(loadBaseSkin))!;
      final events = <String>[];
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 275,
              height: 190,
              child: SkinnedDialogFrame(
                skin: skin,
                title: "Dialog",
                size: const Size(275, 190),
                onClose: () => events.add("close"),
                onDragStart: () => events.add("dragStart"),
                onDragUpdate: () => events.add("dragUpdate"),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.tapAt(const Offset(275 - 11 + 4, 7));
      final gesture = await tester.startGesture(const Offset(50, 6));
      await gesture.moveBy(const Offset(30, 0));
      await gesture.up();
      expect(events, ["close", "dragStart", "dragUpdate"]);
    });
  });
}
