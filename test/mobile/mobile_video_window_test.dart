
import "package:amped/src/mobile/mobile_video_window.dart";
import "package:amped/src/mobile/mobile_window_stack.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin/amped_skin.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "../shell_fakes.dart";
import "mobile_harness.dart";

void main() {
  test("the window is as tall as the picture's shape asks", () {
    expect(mobileVideoHeight(275, null), 202);
    expect(mobileVideoHeight(275, const Size(1920, 1080)), 202);
    expect(mobileVideoHeight(275, const Size(640, 480)), 250);
    // A portrait video: no taller than it is wide.
    expect(mobileVideoHeight(275, const Size(1080, 1920)), 314);
  });

  test("a layout saved without the video window gets it once", () {
    final columns = WindowStack.tidy([
      [SkinWindow.main, SkinWindow.eq],
      [SkinWindow.pl],
    ]);
    expect(
      columns.expand((c) => c).where((w) => w == SkinWindow.video),
      hasLength(1),
    );
  });

  group("on the phone", () {
    late FakeVideoEngine video;
    late MobileHarness harness;

    setUp(() async {
      video = FakeVideoEngine();
      harness = await MobileHarness.start(video: video);
      await harness.player.playlist.add(["/movies/a.mp4"]);
    });
    tearDown(() => harness.stop());

    test("playing a video opens the window and brings it into view", () async {
      final shell = harness.shell;
      expect(shell.isWindowVisible(SkinWindow.video), isFalse);
      await harness.player.playIndex(0);
      expect(shell.isWindowVisible(SkinWindow.video), isTrue);
      expect(shell.revealRequest.value, SkinWindow.video);
    });

    test("closing it stops the video, when that option is on", () async {
      await harness.player.playIndex(0);
      harness.shell.setOpen(SkinWindow.video, false);
      expect(harness.shell.isWindowVisible(SkinWindow.video), isFalse);
      expect(harness.player.playing, isFalse);
    });

    test("closing it leaves the video playing when that is off", () async {
      harness.player.setVideoStopOnClose(false);
      await harness.player.playIndex(0);
      harness.shell.toggle(SkinWindow.video);
      expect(harness.player.playing, isTrue);
    });

    testWidgets("the window names the video, and offers full screen", (
      tester,
    ) async {
      await tester.pumpWidget(
        harness.app(
          Center(
            child: SizedBox(
              width: 550,
              height: 404,
              child: MobileVideoWindow(shell: harness.shell),
            ),
          ),
        ),
      );
      await tester.pump();
      final window = find.byType(VideoWindow);
      expect(tester.widget<VideoWindow>(window).onFullscreen, isNull);

      await tester.runAsync(() => harness.player.playIndex(0));
      video.active = true;
      await tester.pump();
      final shown = tester.widget<VideoWindow>(window);
      expect(shown.title, isNotEmpty);
      expect(shown.badge, isNotEmpty);
      expect(shown.zoomButtons, isFalse);
      expect(shown.onFullscreen, isNotNull);

      shown.onMisc!();
      await tester.pumpAndSettle();
      expect(
        find.text(harness.shell.localizations.videoSubtitles),
        findsWidgets,
      );
      await tester.pumpWidget(const SizedBox());
    });

    test("a new picture size is passed on to the screen", () async {
      var changes = 0;
      harness.shell.addListener(() => changes++);
      video.active = true;
      expect(changes, 1);
    });
  });
}
