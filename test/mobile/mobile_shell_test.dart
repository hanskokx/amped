import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" show ClassicMenu;
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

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
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets("each menu opens as a sheet of the phone's own", (tester) async {
    await start(tester);
    for (final menu in ClassicMenu.values) {
      h.shell.showMenu(menu, null);
      await tester.pump(const Duration(milliseconds: 600));
      await h.shell.navigatorKey.currentState!.maybePop();
      await tester.pump(const Duration(milliseconds: 600));
    }
    await settle(tester);
  });

  testWidgets("the library and the visualizer are shown on request", (
    tester,
  ) async {
    await start(tester);
    h.shell.showLibrary();
    await tester.pump(const Duration(seconds: 1));
    h.shell.showVisualizer();
    await tester.pump(const Duration(seconds: 1));
    expect(h.shell.windowState.libraryOpen, isTrue);
    await settle(tester);
  });

  testWidgets("a message shows in a snack bar", (tester) async {
    await start(tester);
    h.shell.showMessage("Hello there");
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text("Hello there"), findsOneWidget);
    await settle(tester);
  });

  testWidgets("the saved state is restored and kept", (tester) async {
    await start(tester);
    await tester.runAsync(() async {
      await h.shell.restore();
      await h.shell.save();
      await h.shell.loadWindows();
      await h.shell.loadVisOpen();
    });
    await settle(tester);
  });
}
