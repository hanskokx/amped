import "package:amped/src/app/preferences_screen.dart";
import "package:amped/src/features/preferences/preferences_navigation.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "preferences_test_registry.dart";

void main() {
  Future<void> pump(WidgetTester tester, {required bool offersCoffee}) =>
      tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: PreferencesScreen(
              navigation: PreferencesNavigation(),
              registry: testPreferencePages(),
              offersCoffee: offersCoffee,
            ),
          ),
        ),
      );

  testWidgets("the coffee button sits below a shortened sidebar", (
    tester,
  ) async {
    await pump(tester, offersCoffee: true);

    final button = tester.getRect(find.byType(BuyMeACoffeeButton));
    final sidebar = tester.getRect(find.byType(PlatformSidebar));
    expect(button.top, greaterThanOrEqualTo(sidebar.bottom));
    expect(button.center.dx, moreOrLessEquals(sidebar.center.dx));
  });

  testWidgets("without the offer the sidebar has the whole side", (
    tester,
  ) async {
    await pump(tester, offersCoffee: false);

    expect(find.byType(BuyMeACoffeeButton), findsNothing);
    expect(tester.getRect(find.byType(PlatformSidebar)).bottom, 600);
  });

  testWidgets("a window not yet at its size lays out without overflowing", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(860, 20) * 3;
    addTearDown(tester.view.reset);

    await pump(tester, offersCoffee: true);

    expect(tester.takeException(), isNull);
  });
}
