import "package:amped/src/app/fullscreen_video.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_fakes.dart";

class _Controller implements AppWindowController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeVideoEngine video;
  late FakeVideoShell shell;

  setUp(() async {
    video = FakeVideoEngine()..active = true;
    shell = FakeVideoShell(video: video);
    await shell.player.playlist.add(["/movies/a.mp4"]);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(localized(FullscreenVideo(shell: shell)));
    await tester.pump();
  }

  double controlsOpacity(WidgetTester tester) => tester
      .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
      .map((o) => o.opacity)
      .reduce((a, b) => a < b ? a : b);

  testWidgets("Escape leaves fullscreen", (tester) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(shell.videoWindow.calls, ["fullscreen"]);
  });

  testWidgets("the arrows seek and keep the controls shown", (tester) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(controlsOpacity(tester), 1);
  });

  testWidgets("X stops, and leaves a window that stopping left open", (
    tester,
  ) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    expect(shell.videoWindow.calls, isEmpty);
    shell.dialogManager.windows[AmpedDialog.video] = _Controller();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    expect(shell.videoWindow.calls, ["fullscreen"]);
  });

  testWidgets("another key is not taken", (tester) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
    expect(shell.videoWindow.calls, isEmpty);
  });

  testWidgets("the controls fade after a rest and return on movement", (
    tester,
  ) async {
    await pump(tester);
    await tester.pump(FullscreenVideo.idleTime + const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controlsOpacity(tester), 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(const Offset(300, 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controlsOpacity(tester), 1);
  });

  testWidgets("they stay while the pointer is over them", (tester) async {
    await pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(FullscreenVideo)));
    await tester.pump(FullscreenVideo.idleTime + const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controlsOpacity(tester), 1);
    await mouse.moveTo(const Offset(5, 5));
    await tester.pump(FullscreenVideo.idleTime + const Duration(seconds: 1));
  });

  testWidgets("an open list is closed by a press outside it", (tester) async {
    await pump(tester);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == "Subtitles",
      ),
    );
    await tester.pump();
    await tester.tapAt(const Offset(450, 150));
    await tester.pump();
    await tester.pump(FullscreenVideo.idleTime + const Duration(seconds: 1));
  });
}
