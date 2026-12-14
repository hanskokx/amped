import "package:amped/src/common/item_info.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets("an item shows its title, byline and where it comes from", (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ItemInfoList(
            items: [
              ItemInfo(
                location: "https://example.com/one.mp3",
                source: "Internet stream",
                title: "Days Go By",
                artist: "Dirty Vegas",
                album: "Dirty Vegas",
                length: Duration(minutes: 7, seconds: 8),
              ),
            ],
          ),
        ),
      ),
    );
    final text = AppLocalizations.of(tester.element(find.byType(Scaffold)));

    expect(find.text("Days Go By"), findsOneWidget);
    expect(find.text("Dirty Vegas · Dirty Vegas"), findsOneWidget);
    expect(find.text("7:08"), findsOneWidget);
    expect(find.text("Internet stream"), findsOneWidget);
    expect(find.text("https://example.com/one.mp3"), findsOneWidget);
    expect(find.byTooltip(text.itemInfoCopy), findsWidgets);
  });
}
