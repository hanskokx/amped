import "package:amped/src/app/fullscreen_video_controls.dart";
import "package:amped/src/app/video_cast_button.dart";
import "package:amped/src/app/video_view.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "shell_fakes.dart";

void main() {
  late FakeVideoEngine video;
  late FakeVideoShell shell;

  setUp(() async {
    video = FakeVideoEngine();
    shell = FakeVideoShell(video: video);
    await shell.player.playlist.add(["/movies/a.mp4"]);
  });

  test("a picture is classed by its larger side", () {
    expect(VideoSizeClass.of(const Size(640, 480)), VideoSizeClass.sd);
    expect(VideoSizeClass.of(const Size(1280, 720)), VideoSizeClass.hd);
    expect(VideoSizeClass.of(const Size(1920, 800)), VideoSizeClass.fhd);
    expect(VideoSizeClass.of(const Size(2560, 1080)), VideoSizeClass.qhd);
    expect(VideoSizeClass.of(const Size(3840, 1600)), VideoSizeClass.uhd4k);
    expect(VideoSizeClass.of(const Size(7680, 4320)), VideoSizeClass.uhd8k);
    expect(VideoSizeClass.uhd4k.label, "4K");
  });

  test("playback time keeps its width as it counts", () {
    String time(int elapsed, int total) => ClassicVideoWindow.playbackTime(
      Duration(seconds: elapsed),
      Duration(seconds: total),
    );
    expect(time(309, 2530), "05:09 / 42:10");
    expect(time(309, 6110), "0:05:09 / 1:41:50");
    expect(time(5000, 60), "01:00 / 01:00");
    expect(time(-4, 60), "00:00 / 01:00");
  });

  testWidgets("two quick clicks toggle fullscreen, one does not", (
    tester,
  ) async {
    await tester.pumpWidget(localized(VideoView(shell: shell)));
    await tester.tapAt(const Offset(450, 300));
    expect(shell.videoWindow.calls, isEmpty);
    await tester.tapAt(const Offset(450, 300));
    expect(shell.videoWindow.calls, ["fullscreen"]);
  });

  testWidgets("two clicks far apart are two single clicks", (tester) async {
    await tester.pumpWidget(localized(VideoView(shell: shell)));
    await tester.tapAt(const Offset(300, 300));
    await tester.tapAt(const Offset(600, 300));
    expect(shell.videoWindow.calls, isEmpty);
  });

  testWidgets("a right click opens the video menu", (tester) async {
    await tester.pumpWidget(localized(VideoView(shell: shell)));
    final gesture = await tester.startGesture(
      const Offset(450, 300),
      buttons: kSecondaryButton,
    );
    await gesture.up();
    expect(shell.menus, hasLength(1));
    expect(shell.menus.single, isNotEmpty);
    // The Cast entry looks for devices for a few seconds.
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets("a click of another button opens no menu", (tester) async {
    await tester.pumpWidget(localized(VideoView(shell: shell)));
    final gesture = await tester.startGesture(
      const Offset(450, 300),
      buttons: kMiddleMouseButton,
    );
    await gesture.up();
    expect(shell.menus, isEmpty);
  });

  testWidgets("a network share's video has no cast button", (tester) async {
    SourceLocation.shareCheck = (location) => location.contains("nas");
    addTearDown(() => SourceLocation.shareCheck = null);
    await tester.pumpWidget(localized(VideoCastButton(shell: shell)));
    expect(find.byType(CastButton), findsOneWidget);
    shell.player.playlist.clear();
    await shell.player.playlist.add([SourceLocation.build("nas", "a.mp4")]);
    await tester.pumpWidget(
      localized(VideoCastButton(shell: shell, size: 20)),
    );
    expect(find.byType(CastButton), findsNothing);
  });

  testWidgets("without a video there is the idle picture", (tester) async {
    shell = FakeVideoShell();
    await tester.pumpWidget(localized(VideoView(shell: shell)));
    expect(find.byType(Texture), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets("the picture shows once the video has a texture", (tester) async {
    await tester.pumpWidget(localized(VideoView(shell: shell)));
    expect(find.byType(Texture), findsNothing);
    video.active = true;
    video.textureId.value = 7;
    await tester.pump();
    expect(find.byType(Texture), findsOneWidget);
  });

  testWidgets("controls fade in when the pointer is over a playing video", (
    tester,
  ) async {
    video.active = true;
    await tester.pumpWidget(
      localized(VideoView(shell: shell, controls: true)),
    );
    expect(find.byType(WindowedVideoControls), findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(const Offset(450, 300));
    await tester.pump(const Duration(milliseconds: 300));
    final opacities = tester.widgetList<AnimatedOpacity>(
      find.byType(AnimatedOpacity),
    );
    expect(opacities.every((o) => o.opacity == 1), isTrue);
    await mouse.moveTo(const Offset(2000, 2000));
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester
          .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .every((o) => o.opacity == 0),
      isTrue,
    );
  });

  testWidgets("a video slot takes the video from its window while shown", (
    tester,
  ) async {
    await tester.pumpWidget(localized(VideoSlot(shell: shell)));
    await tester.pump();
    expect(shell.modernVideo.calls, ["attach"]);
    await tester.pumpWidget(localized(const SizedBox()));
    await tester.pump();
    expect(shell.modernVideo.calls, ["attach", "detach"]);
  });
}
