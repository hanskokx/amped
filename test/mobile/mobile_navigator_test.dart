import "package:amped/src/mobile/mobile_navigator.dart";
import "package:amped_core/amped_core.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final key = GlobalKey<NavigatorState>();
  late MobileNavigator navigator;
  var built = 0;

  Future<void> pumpApp(WidgetTester tester) async {
    built = 0;
    navigator = MobileNavigator(
      navigator: () => key.currentState,
      pages: {
        AppDestination.preferences: (_) {
          built++;
          return const Text("preferences");
        },
      },
    );
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: key,
        color: const Color(0xFF000000),
        builder: (_, child) => child!,
        home: const Text("player"),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
      ),
    );
  }

  testWidgets("opening a destination shows its page", (tester) async {
    await pumpApp(tester);

    navigator.open(AppDestination.preferences);
    await tester.pumpAndSettle();

    expect(find.text("preferences"), findsOneWidget);
    expect(navigator.isOpen(AppDestination.preferences), isTrue);
  });

  testWidgets("the skins and the media sources are pages of their own", (
    tester,
  ) async {
    await pumpApp(tester);
    final pages = MobileNavigator(
      navigator: () => key.currentState,
      pages: {
        AppDestination.skins: (_) => const Text("skins"),
        AppDestination.mediaSources: (_) => const Text("sources"),
      },
    );

    pages.open(AppDestination.skins);
    await tester.pumpAndSettle();
    expect(find.text("skins"), findsOneWidget);
    expect(pages.isOpen(AppDestination.mediaSources), isFalse);

    pages.close(AppDestination.skins);
    pages.open(AppDestination.mediaSources);
    await tester.pumpAndSettle();
    expect(find.text("sources"), findsOneWidget);
  });

  testWidgets("opening it again leaves the page that is there", (tester) async {
    await pumpApp(tester);

    navigator.open(AppDestination.preferences);
    await tester.pumpAndSettle();
    navigator.open(AppDestination.preferences);
    await tester.pumpAndSettle();

    expect(built, 1);
  });

  testWidgets("closing it goes back to the player", (tester) async {
    await pumpApp(tester);
    navigator.open(AppDestination.preferences);
    await tester.pumpAndSettle();

    navigator.close(AppDestination.preferences);
    await tester.pumpAndSettle();

    expect(find.text("preferences"), findsNothing);
    expect(navigator.isOpen(AppDestination.preferences), isFalse);
  });

  testWidgets("a page the user backs out of is not open any more", (
    tester,
  ) async {
    await pumpApp(tester);
    navigator.open(AppDestination.preferences);
    await tester.pumpAndSettle();

    key.currentState!.pop();
    await tester.pumpAndSettle();

    expect(navigator.isOpen(AppDestination.preferences), isFalse);
  });

  testWidgets("a destination with no page does nothing", (tester) async {
    await pumpApp(tester);

    navigator.open(AppDestination.about);
    await tester.pumpAndSettle();

    expect(navigator.isOpen(AppDestination.about), isFalse);
  });
}
