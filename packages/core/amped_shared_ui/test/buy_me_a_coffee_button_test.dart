import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_svg/flutter_svg.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget _app(ThemeMode mode, VoidCallback onPressed) => MaterialApp(
  themeMode: mode,
  theme: ThemeData.light(),
  darkTheme: ThemeData.dark(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: BuyMeACoffeeButton(onPressed: onPressed)),
);

void main() {
  test("the button leads to the Buy Me a Coffee page", () {
    expect(buyMeACoffeeUrl.toString(), "https://buymeacoffee.com/amped.player");
  });

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets("draws the artwork and answers a tap in $mode", (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(_app(mode, () => taps++));
      await tester.pump();

      expect(find.byType(SvgPicture), findsOneWidget);
      await tester.tap(find.byType(BuyMeACoffeeButton));
      expect(taps, 1);
    });
  }

  testWidgets("is a labeled, tooltipped button", (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(ThemeMode.light, () {}));
    await tester.pump();

    expect(
      tester.getSemantics(find.byType(BuyMeACoffeeButton)),
      matchesSemantics(
        label: "Buy me a coffee",
        isButton: true,
        hasTapAction: true,
      ),
    );
    expect(find.byTooltip("Buy me a coffee"), findsOneWidget);
    handle.dispose();
  });
}
