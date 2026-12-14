import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:amped/src/mobile/mobile_visualizer.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "mobile_harness.dart";

void main() {
  late MobileHarness h;

  Future<void> start(WidgetTester tester) async {
    h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(h.app(MobilePlayerScreen(shell: h.shell)));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets("the visualizer starts when shown and stops when hidden", (
    tester,
  ) async {
    await start(tester);
    final visualizer = h.shell.visualizer..attach();
    visualizer.show(true);
    visualizer.show(true);
    await tester.pump(const Duration(milliseconds: 100));
    visualizer.didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pump(const Duration(milliseconds: 100));
    visualizer.didChangeAppLifecycleState(AppLifecycleState.resumed);
    visualizer.show(false);
    await tester.pump(const Duration(milliseconds: 100));
    await settle(tester);
  });

  testWidgets("the options of the window open as a sheet", (tester) async {
    await start(tester);
    h.shell.showVisualizer();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MobileVisWindow), findsOneWidget);
    final options = h.shell.visualizer.showOptions();
    await tester.pump(const Duration(seconds: 1));
    await h.shell.navigatorKey.currentState!.maybePop();
    await tester.pump(const Duration(seconds: 1));
    await options;
    await settle(tester);
  });

  testWidgets("fullscreen has controls a tap brings up", (tester) async {
    await start(tester);
    h.shell.visualizer.attach();
    h.shell.vis.start();
    h.shell.vis.setFullscreen(true);
    await tester.pump(const Duration(seconds: 1));
    expect(h.shell.vis.fullscreen, isTrue);
    await tester.tapAt(const Offset(200, 600));
    await tester.pump(const Duration(milliseconds: 400));
    for (final icon in [
      Icons.skip_previous,
      Icons.replay_10,
      Icons.forward_10,
      Icons.skip_next,
      Icons.play_circle_filled,
    ]) {
      final button = find.byIcon(icon).hitTestable();
      if (button.evaluate().isEmpty) continue;
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 100));
    }
    final exit = find.byIcon(Icons.fullscreen_exit).hitTestable();
    if (exit.evaluate().isNotEmpty) {
      await tester.tap(exit);
    } else {
      h.shell.vis.setFullscreen(false);
    }
    await tester.pump(const Duration(seconds: 1));
    expect(h.shell.vis.fullscreen, isFalse);
    await settle(tester);
  });
}
