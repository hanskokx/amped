import "package:amped/src/app/fullscreen_vis.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "shell_fakes.dart";
import "vis_test_host.dart";

class _Shell extends FakeVideoShell {
  _Shell({required super.video});

  @override
  late final VisHost vis = TestVisHost(player);
}

void main() {
  late _Shell shell;

  setUp(() async {
    shell = _Shell(video: FakeVideoEngine());
    await shell.player.playlist.add(["/music/a.mp3"]);
    shell.vis.setFullscreen(true);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(localized(FullscreenVisualizer(shell: shell)));
    await tester.pump();
  }

  double controlsOpacity(WidgetTester tester) => tester
      .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
      .map((o) => o.opacity)
      .reduce((a, b) => a < b ? a : b);

  Finder button(String label) =>
      find.byWidgetPredicate((w) => w is VideoButton && w.label == label);

  testWidgets("the controls fade after a rest and return on movement", (
    tester,
  ) async {
    await pump(tester);
    await tester.pump(
      FullscreenVisualizer.idleTime + const Duration(seconds: 1),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(controlsOpacity(tester), 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(const Offset(300, 300));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controlsOpacity(tester), 1);
  });

  testWidgets("the pointer shows only while the controls do", (tester) async {
    await pump(tester);
    MouseCursor pictureCursor() => tester
        .widgetList<MouseRegion>(
          find.descendant(
            of: find.byType(VisFlow),
            matching: find.byType(MouseRegion),
          ),
        )
        .first
        .cursor;
    expect(pictureCursor(), MouseCursor.defer);
    await tester.pump(
      FullscreenVisualizer.idleTime + const Duration(seconds: 1),
    );
    expect(pictureCursor(), SystemMouseCursors.none);
  });

  testWidgets("Space pauses with the controls and resumes without them", (
    tester,
  ) async {
    await pump(tester);
    shell.player
      ..playing = true
      ..paused = false;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(shell.player.paused, isTrue);
    await tester.pump(
      FullscreenVisualizer.idleTime + const Duration(seconds: 1),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(controlsOpacity(tester), 1);

    // With the mouse on them, too.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(FullscreenVisualizer)));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(shell.player.paused, isFalse);
    expect(controlsOpacity(tester), 0);
    // Resuming started the progress ticker.
    shell.player.stop();
  });

  testWidgets("the app's playback keys work, and show the controls", (
    tester,
  ) async {
    await pump(tester);
    await tester.pump(
      FullscreenVisualizer.idleTime + const Duration(seconds: 1),
    );
    shell.player
      ..playing = true
      ..paused = false;
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.pump(const Duration(milliseconds: 400));
    expect(shell.player.playing, isFalse);
    expect(controlsOpacity(tester), 1);
    final volume = shell.player.volume;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(shell.player.volume, volume - 4);
    // Keys that open files are left alone: the screen covers the dialog.
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.keyL), isFalse);
    await tester.pump(
      FullscreenVisualizer.idleTime + const Duration(seconds: 1),
    );
  });

  testWidgets("skips are 15 seconds, and there are no track lists", (
    tester,
  ) async {
    await pump(tester);
    expect(button("Back 15 seconds"), findsOneWidget);
    expect(button("Forward 15 seconds"), findsOneWidget);
    expect(button("Back 10 seconds"), findsNothing);
    expect(button("Audio track"), findsNothing);
  });

  testWidgets("the visualization's buttons change it", (tester) async {
    await pump(tester);
    final random = shell.vis.random;
    await tester.tap(button("Random visualizations"));
    expect(shell.vis.random, !random);
    await tester.tap(button("Previous visualization"));
    await tester.tap(button("Next visualization"));
  });

  testWidgets("stop keeps the screen, and exit leaves it", (tester) async {
    await pump(tester);
    await tester.tap(button("Stop"));
    expect(shell.vis.fullscreen, isTrue);
    await tester.tap(button("Exit fullscreen"));
    expect(shell.vis.fullscreen, isFalse);
  });
}
