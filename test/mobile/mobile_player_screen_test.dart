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
}
