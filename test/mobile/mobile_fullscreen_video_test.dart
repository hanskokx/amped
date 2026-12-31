import "package:amped/src/mobile/mobile_fullscreen_video.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "../shell_fakes.dart";
import "mobile_harness.dart";

void main() {
  late FakeVideoEngine video;
  late MobileHarness harness;
  final orientations = <Object?>[];

  Future<void> start(WidgetTester tester) async {
    video = FakeVideoEngine();
    await tester.runAsync(() async {
      harness = await MobileHarness.start(video: video);
      await harness.player.playlist.add(["/movies/a.mp4", "/music/b.mp3"]);
    });
    orientations.clear();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == "SystemChrome.setPreferredOrientations") {
          orientations.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async => harness.stop());
    });
  }

  Future<void> pumpPicture(WidgetTester tester) async {
    await tester.pumpWidget(
      harness.app(
        MobileVideoGestures(
          shell: harness.shell,
          child: const SizedBox.expand(key: ValueKey("picture")),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> play(WidgetTester tester) async {
    await tester.runAsync(() => harness.player.playIndex(0));
    await tester.pump();
  }

  final fullscreen = find.byType(MobileFullscreenVideo);
  final picture = find.byType(MobileVideoGestures);

  test("a swipe takes some travel or some speed, the right way", () {
    expect(isSwipe(48, 0), isTrue);
    expect(isSwipe(10, 300), isTrue);
    expect(isSwipe(47, 299), isFalse);
    expect(isSwipe(-100, -1000), isFalse);
  });

  testWidgets("swiping up fills the screen and down comes back", (
    tester,
  ) async {
    await start(tester);
    await pumpPicture(tester);
    await play(tester);
    await tester.fling(picture, const Offset(0, -200), 800);
    await tester.pumpAndSettle();
    expect(fullscreen, findsOneWidget);
    // FakeVideoEngine's picture is 1920×1080.
    expect(orientations.last, [
      "DeviceOrientation.landscapeLeft",
      "DeviceOrientation.landscapeRight",
    ]);
    await tester.fling(fullscreen, const Offset(0, 200), 800);
    await tester.pumpAndSettle();
    expect(fullscreen, findsNothing);
    expect(orientations.last, <String>[]);
  });

  testWidgets("a double tap fills the screen", (tester) async {
    await start(tester);
    await pumpPicture(tester);
    await play(tester);
    await tester.tap(picture);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(picture);
    await tester.pumpAndSettle();
    expect(fullscreen, findsOneWidget);
    // Ends the player's clock, which would outlast the test.
    harness.player.stop();
    await tester.pumpAndSettle();
  });

  testWidgets("the controls have a way out", (tester) async {
    await start(tester);
    await pumpPicture(tester);
    await play(tester);
    await tester.fling(picture, const Offset(0, -200), 800);
    await tester.pumpAndSettle();
    await tester.tap(fullscreen);
    await tester.pump();
    await tester.tap(find.byTooltip("Exit full screen"));
    await tester.pumpAndSettle();
    expect(fullscreen, findsNothing);
  });

  testWidgets("the controls seek and step through the playlist", (
    tester,
  ) async {
    await start(tester);
    // Videos only, so stepping stays in full screen.
    await tester.runAsync(() async {
      harness.player.playlist.clear();
      await harness.player.playlist.add(["/movies/a.mp4", "/movies/b.mp4"]);
    });
    await pumpPicture(tester);
    await play(tester);
    await tester.fling(picture, const Offset(0, -200), 800);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(100, 100));
    await tester.pump();

    final slider = find.byType(PlatformSlider);
    if (slider.evaluate().isNotEmpty) {
      tester.widget<PlatformSlider>(slider).onChanged!(5);
      await tester.pump();
      expect(harness.player.elapsedSec, 5);
    }
    String? playing() => harness.player.playlist.currentEntry?.location;
    Future<void> press(String button) async {
      await tester.tap(find.byTooltip(button));
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
    }

    await press("Next");
    expect(playing(), "/movies/b.mp4");
    await press("Previous");
    expect(playing(), "/movies/a.mp4");
    expect(fullscreen, findsOneWidget);
    // Ends the player's clock, which would outlast the test.
    harness.player.stop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets("swiping up does nothing while no video plays", (tester) async {
    await start(tester);
    await pumpPicture(tester);
    await tester.fling(picture, const Offset(0, -200), 800);
    await tester.pumpAndSettle();
    expect(fullscreen, findsNothing);
  });

  testWidgets("it leaves by itself when the player stops", (tester) async {
    await start(tester);
    await pumpPicture(tester);
    await play(tester);
    await tester.fling(picture, const Offset(0, -200), 800);
    await tester.pumpAndSettle();
    harness.player.stop();
    await tester.pumpAndSettle();
    expect(fullscreen, findsNothing);
  });

  testWidgets("a stop while Back is leaving keeps the player", (tester) async {
    await start(tester);
    await pumpPicture(tester);
    await play(tester);
    await tester.fling(picture, const Offset(0, -200), 800);
    await tester.pumpAndSettle();
    harness.shell.navigatorKey.currentState!.pop();
    await tester.pump(const Duration(milliseconds: 50));
    harness.player.stop();
    await tester.pumpAndSettle();
    expect(picture, findsOneWidget);
  });

  testWidgets("it leaves for a sound track", (tester) async {
    await start(tester);
    await pumpPicture(tester);
    await play(tester);
    await tester.fling(picture, const Offset(0, -200), 800);
    await tester.pumpAndSettle();
    await tester.runAsync(() => harness.player.playIndex(1));
    await tester.pumpAndSettle();
    expect(fullscreen, findsNothing);
  });

  testWidgets("a tap shows controls that pause, then hide", (tester) async {
    await start(tester);
    await pumpPicture(tester);
    await play(tester);
    await tester.fling(picture, const Offset(0, -200), 800);
    await tester.pumpAndSettle();
    expect(find.byTooltip("Pause"), findsNothing);
    await tester.tapAt(const Offset(100, 100));
    await tester.pump();
    await tester.tap(find.byTooltip("Pause"));
    await tester.pump();
    expect(harness.player.paused, isTrue);
    expect(find.byTooltip("Play"), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byTooltip("Play"), findsNothing);
  });

  testWidgets("the subtitles button offers off and the subtitle tracks", (
    tester,
  ) async {
    await start(tester);
    await pumpPicture(tester);
    await play(tester);
    await tester.fling(picture, const Offset(0, -200), 800);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(100, 100));
    await tester.pump();
    await tester.tap(find.byTooltip("Subtitles"));
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    // Off and the fake's track it can show, and nothing else: no audio
    // tracks, no full screen — this is the subtitles' own list. The
    // unsupported track is out, as a phone's menu leaves out what it cannot
    // act on.
    expect(find.text("Off"), findsOneWidget);
    expect(find.text("en"), findsOneWidget);
    expect(find.text("Forced (Unsupported)"), findsNothing);
    expect(find.text("Fullscreen"), findsNothing);
    // Picking a track chooses it.
    await tester.tap(find.text("en"));
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(video.calls, contains("subtitle s1"));
    // Ends the controls' clock, which would outlast the test.
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets("the subtitles button is gone when the video has none", (
    tester,
  ) async {
    await start(tester);
    video.subtitleTracks = const [];
    await pumpPicture(tester);
    await play(tester);
    await tester.fling(picture, const Offset(0, -200), 800);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(100, 100));
    await tester.pump();
    expect(find.byTooltip("Subtitles"), findsNothing);
    // The other controls stay.
    expect(find.byTooltip("Pause"), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
  });
}
