import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/mobile_preferences_pages.dart";
import "package:amped/src/mobile/mobile_update_page.dart";
import "package:amped_general_preferences/amped_general_preferences.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_updates/amped_updates.dart";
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
    testWidgets("a phone's copy ${store ? "from" : "not from"} a store", (
      tester,
    ) async {
      final harness = (await tester.runAsync(
        () => MobileHarness.start(bridge: _Bridge(store: store)),
      ))!;
      addTearDown(() => tester.runAsync(harness.stop));
      final shell = harness.shell;
      var checks = 0;
      await tester.runAsync(shell.loadInstallSource);
      await tester.pumpWidget(harness.app(const Scaffold()));

      shell.startUpdates(
        api: UpdatesApi(detect: () async => null),
        checker: UpdateChecker(
          releaseUrl: UpdatesApi.website,
          interval: const Duration(hours: 1),
          currentVersion: "0.6.0",
          platform: "ios",
          fetch: (_) async {
            checks++;
            return '{"version":"0.7.0","body":"- [mobile] For phones."}';
          },
        ),
      );
      await tester.pumpAndSettle();

      final general = mobilePreferencePages(
        shell,
      ).firstWhere((p) => p.spec.page == generalPage);
      final groups = general.groups(shell.localizations).map((g) => g.id);
      if (store) {
        expect(shell.updates, isNull);
        expect(checks, 0);
        expect(groups, isNot(contains("updateChecks")));
        expect(find.byType(MobileUpdatePage), findsNothing);
      } else {
        expect(groups, contains("updateChecks"));
        expect(find.byType(MobileUpdatePage), findsOneWidget);
        expect(find.text("Amped 0.7.0 is available."), findsOneWidget);
        // An iPhone can't install it, so it links out.
        expect(find.text("Go to downloads"), findsOneWidget);
        expect(find.byType(BuyMeACoffeeButton), findsNothing);
        await tester.tap(find.text("Ignore"));
        await tester.pumpAndSettle();
        expect(find.byType(MobileUpdatePage), findsNothing);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
