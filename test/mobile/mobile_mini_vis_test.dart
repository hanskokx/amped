import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "mobile_harness.dart";

void main() {
  late MobileHarness h;

  /// The player screen with a track playing, and the middle of the main
  /// window's visualization.
  Future<Offset> start(WidgetTester tester) async {
    h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(h.app(MobilePlayerScreen(shell: h.shell)));
    await tester.runAsync(
      () => h.player.playlist.add(["${h.dir.path}/a.mp3"]),
    );
    h.player.playlist.setCurrent(0);
    h.player.playing = true;
    h.shell.visualizer.attach();
    h.player.cycleClassicVis();
    await tester.pump(const Duration(seconds: 1));
    return tester.getCenter(find.byType(ClassicVisView));
  }

  Future<void> settle(WidgetTester tester) async {
    h.player.playing = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets("a tap changes the mini visualization", (tester) async {
    final vis = await start(tester);
    final before = h.player.classicVis.mode;

    await tester.tapAt(vis);
    await tester.pump(const Duration(milliseconds: 100));

    expect(h.player.classicVis.mode, isNot(before));
    expect(h.shell.vis.fullscreen, isFalse);
    await settle(tester);
  });

  testWidgets("a double tap fills the screen with the visualizer", (
    tester,
  ) async {
    final vis = await start(tester);
    final before = h.player.classicVis.mode;

    await tester.tapAt(vis);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(vis);
    await tester.pump(const Duration(seconds: 1));

    expect(h.player.classicVis.mode, before);
    expect(h.shell.vis.fullscreen, isTrue);

    // Its window isn't open, so leaving the screen stops it.
    await h.shell.navigatorKey.currentState!.maybePop();
    await tester.pump(const Duration(seconds: 1));
    expect(h.shell.vis.isRunning, isFalse);
    await settle(tester);
  });
}
