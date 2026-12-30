import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/mobile_about_page.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "mobile_harness.dart";

class _Bridge extends DeviceBridge {
  _Bridge({required this.store});

  final bool store;

  @override
  Future<bool> fromStore() async => store;
}

void main() {
  for (final store in [true, false]) {
    testWidgets("a copy ${store ? "from" : "not from"} a store", (
      tester,
    ) async {
      final harness = (await tester.runAsync(
        () => MobileHarness.start(bridge: _Bridge(store: store)),
      ))!;
      addTearDown(() => tester.runAsync(harness.stop));
      final shell = harness.shell;
      final coffee = shell.localizations.buyMeACoffee;

      // Nothing is offered until the phone has answered.
      expect(shell.offersCoffee, isFalse);
      await tester.runAsync(shell.loadInstallSource);

      expect(shell.offersCoffee, !store);
      expect(
        shell.menus.mainMenu().map((item) => item.label).contains(coffee),
        !store,
      );
      await tester.pumpWidget(harness.app(MobileAboutPage(shell: shell)));
      await tester.pump();
      // The main menu has it: the About page on a phone never does.
      expect(find.byType(BuyMeACoffeeButton), findsNothing);
      await tester.pumpWidget(harness.app(const Scaffold()));
      shell.showMainMenu();
      await tester.pumpAndSettle();
      expect(find.text(coffee), findsNothing);
      if (store) {
        expect(find.byType(BuyMeACoffeeButton), findsNothing);
      } else {
        final button = tester.getRect(find.byType(BuyMeACoffeeButton));
        final about = tester.getRect(
          find.text(shell.localizations.aboutAmpedTitle),
        );
        final sheet = tester.getRect(find.byType(BottomSheet));
        expect(button.top, greaterThan(about.bottom));
        expect(button.center.dx, closeTo(sheet.center.dx, 0.5));
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets("webOS has no store: the button shows, the updater does not", (
    tester,
  ) async {
    final harness = (await tester.runAsync(
      // A phone that cannot say where the app is from is taken for a store's.
      () => MobileHarness.start(bridge: _Bridge(store: true), webOS: true),
    ))!;
    addTearDown(() => tester.runAsync(harness.stop));
    final shell = harness.shell;

    await tester.runAsync(shell.loadInstallSource);
    shell.startUpdates();

    expect(shell.offersCoffee, isTrue);
    expect(shell.updates, isNull);

    await tester.pumpWidget(harness.app(const Scaffold()));
    shell.showMainMenu();
    await tester.pumpAndSettle();
    expect(find.byType(BuyMeACoffeeButton), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
