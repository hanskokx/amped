import "package:amped/src/mobile/mobile_player_screen.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "mobile_harness.dart";

void main() {
  testWidgets("the player screen is drawn", (tester) async {
    final h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(h.app(MobilePlayerScreen(shell: h.shell)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MobilePlayerScreen), findsOneWidget);
  });

  // Started by the playback service, the app draws with no window yet.
  testWidgets("the screen recovers from a first layout with no size", (
    tester,
  ) async {
    final h = (await tester.runAsync(MobileHarness.start))!;
    addTearDown(() => tester.runAsync(h.stop));
    Widget screenOf(Size size) => h.app(
      Center(
        child: SizedBox.fromSize(
          size: size,
          child: MobilePlayerScreen(shell: h.shell),
        ),
      ),
    );

    await tester.pumpWidget(screenOf(Size.zero));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(screenOf(const Size(400, 600)));
    await tester.pump(const Duration(seconds: 7));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey("window-main")), findsOneWidget);
  });
}
