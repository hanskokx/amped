import "dart:convert";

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

  testWidgets("several items are pages, swiped or stepped through", (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ItemInfoList(
            items: [
              ItemInfo(location: "a.mp3", source: "Local file", title: "One"),
              ItemInfo(location: "b.mp3", source: "Local file", title: "Two"),
              ItemInfo(location: "c.mp3", source: "Local file", title: "Three"),
            ],
          ),
        ),
      ),
    );
    final text = AppLocalizations.of(tester.element(find.byType(Scaffold)));
    expect(find.text(text.itemInfoPosition(1, 3)), findsOneWidget);
    expect(find.text("One"), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey("item-info-pages")),
      const Offset(-600, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text("Two"), findsOneWidget);
    expect(find.text(text.itemInfoPosition(2, 3)), findsOneWidget);

    await tester.tap(find.byTooltip(text.itemInfoNext));
    await tester.pumpAndSettle();
    expect(find.text("Three"), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_right),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets("a subscription offers Unsubscribe below the item", (
    tester,
  ) async {
    var unsubscribed = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ItemInfoList(
            items: const [
              ItemInfo(
                location: "https://example.com/feed.xml",
                source: "Podcast: My Show",
                title: "My Show",
                episodes: 12,
              ),
            ],
            onUnsubscribe: () => unsubscribed++,
          ),
        ),
      ),
    );
    final text = AppLocalizations.of(tester.element(find.byType(Scaffold)));

    final button = find.text(text.mlMenuUnsubscribe);
    expect(button, findsOneWidget);
    await tester.tap(button);
    expect(unsubscribed, 1);
  });

  testWidgets("the artwork replaces the icon once it is read", (tester) async {
    // A one pixel PNG.
    final png = base64Decode(
      "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==",
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ItemInfoList(
            items: const [ItemInfo(location: "a", source: "Podcast")],
            readCover: (_) async => png,
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.audio_file_outlined), findsOneWidget);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();

    expect(find.byKey(const ValueKey("item-info-cover")), findsOneWidget);
    expect(find.byIcon(Icons.audio_file_outlined), findsNothing);
  });
}
