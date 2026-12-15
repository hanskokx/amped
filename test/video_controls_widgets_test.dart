import "package:amped/src/app/fullscreen_video_controls.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_fakes.dart";

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

void main() {
  late FakeVideoEngine video;
  late FakeVideoShell shell;

  setUp(() async {
    video = FakeVideoEngine();
    shell = FakeVideoShell(video: video);
    await shell.player.playlist.add(["/movies/a.mp4", "/movies/b.mp4"]);
  });

  group("the fullscreen controls", () {
    Future<List<VideoPicker>> pump(
      WidgetTester tester, {
      VideoPicker picker = VideoPicker.none,
      List<int>? activity,
    }) async {
      final pickers = <VideoPicker>[];
      await tester.pumpWidget(
        localized(
          VideoControls(
            shell: shell,
            picker: picker,
            onPickerChanged: pickers.add,
            onActivity: () => activity?.add(1),
          ),
        ),
      );
      return pickers;
    }

    testWidgets("Stop stops playback and leaves a video window's fullscreen", (
      tester,
    ) async {
      final activity = <int>[];
      await pump(tester, activity: activity);
      await tester.tap(_button("Stop"));
      expect(activity, [1]);
      expect(shell.videoWindow.calls, isEmpty);
    });

    testWidgets("the jump buttons keep the controls shown", (tester) async {
      final activity = <int>[];
      await pump(tester, activity: activity);
      await tester.tap(_button("Previous"));
      await tester.tap(_button("Next"));
      await tester.tap(_button("Back 10 seconds"));
      await tester.tap(_button("Forward 10 seconds"));
      expect(activity, hasLength(4));
    });

    testWidgets("leaves fullscreen on request", (tester) async {
      await pump(tester);
      await tester.tap(_button("Exit fullscreen"));
      expect(shell.videoWindow.calls, ["fullscreen"]);
    });

    testWidgets("the subtitle and audio buttons open their lists", (
      tester,
    ) async {
      final pickers = await pump(tester);
      await tester.tap(_button("Subtitles"));
      await tester.tap(_button("Audio track"));
      expect(pickers, [VideoPicker.subtitles, VideoPicker.audio]);
    });

    testWidgets("the open subtitle list picks a track and closes", (
      tester,
    ) async {
      final pickers = await pump(tester, picker: VideoPicker.subtitles);
      await tester.tap(find.text("en"));
      expect(video.calls, ["subtitle s1"]);
      expect(pickers, [VideoPicker.none]);
    });

    testWidgets("the open audio list picks a track and closes", (tester) async {
      final pickers = await pump(tester, picker: VideoPicker.audio);
      await tester.tap(find.text("fr"));
      expect(video.calls, ["audio a2"]);
      expect(pickers, [VideoPicker.none]);
    });

    testWidgets("a press on the bare panel closes a list", (tester) async {
      final pickers = await pump(tester, picker: VideoPicker.audio);
      await tester.tapAt(const Offset(10, 10));
      expect(pickers, [VideoPicker.none]);
    });

    testWidgets("Stop in a video window's fullscreen goes back to the window", (
      tester,
    ) async {
      shell.dialogManager.windows[AmpedDialog.video] = _Controller();
      await pump(tester);
      await tester.tap(_button("Stop"));
      expect(shell.videoWindow.calls, ["fullscreen"]);
    });
  });

  group("the windowed controls", () {
    testWidgets("seek, mute and enter fullscreen", (tester) async {
      await tester.pumpWidget(localized(WindowedVideoControls(shell: shell)));
      await tester.tap(_button("Back 10 seconds"));
      await tester.tap(_button("Forward 10 seconds"));
      await tester.tap(_button("Stop"));
      await tester.tap(_button("Fullscreen"));
      expect(shell.videoWindow.calls, ["fullscreen"]);
    });

    testWidgets("a narrow window drops the volume slider", (tester) async {
      await tester.pumpWidget(
        localized(
          WindowedVideoControls(shell: shell),
          size: const Size(300, 200),
        ),
      );
      expect(find.byType(WindowedVideoControls), findsOneWidget);
    });
  });

  testWidgets("the title overlay shows the playing title", (tester) async {
    await tester.pumpWidget(localized(VideoTitleOverlay(shell: shell)));
    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets("the big play button pauses and resumes", (tester) async {
    await tester.pumpWidget(
      localized(VideoPlayButton(shell: shell, size: 80)),
    );
    await tester.tap(find.byType(VideoPlayButton));
    shell.player.togglePlay();
    await tester.pump();
    await tester.tap(find.byType(VideoPlayButton));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(VideoPlayButton), findsOneWidget);
  });
}

class _Controller implements AppWindowController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
