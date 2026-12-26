import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

/// [LibraryViewController.showDetails]: the episode information entry of a
/// menu opening the Details of an episode the view lists.
void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  Future<LibraryViewController> show(
    WidgetTester tester, {
    required bool touch,
    LibraryViewSettings settings = const LibraryViewSettings(sourceId: "p"),
    bool podcast = true,
  }) async {
    final library = MediaLibrary();
    await library.fill(
      (add, _) async => add([
        const TrackTags(
          "one",
          album: "Show",
          title: "Alpha",
          description: "About alpha",
        ),
        const TrackTags(
          "two",
          album: "Show",
          title: "Bravo",
          description: "About bravo",
        ),
      ]),
    );
    if (touch) {
      tester.view.physicalSize = const Size(1170, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
    }
    final controller = LibraryViewController();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          LibraryBrowserLocalizations.delegate,
        ],
        home: Scaffold(
          body: LibraryView(
            controller: controller,
            touch: touch,
            sourcesOnTop: touch,
            library: MediaLibrary(),
            settings: settings,
            sections: [
              LibrarySourceSection(
                id: "podcasts",
                kind: LibrarySourceKind.podcasts,
                sources: [
                  LibrarySource(
                    id: "p",
                    label: "Server",
                    library: library,
                    podcast: podcast,
                  ),
                ],
              ),
            ],
            colors: const PlEditConfig(),
            localizations: l,
            onPlay: (_) {},
            onEnqueue: (_) {},
            onAddMedia: () {},
            onContextMenu: (_) {},
          ),
        ),
      ),
    );
    await settle(tester);
    return controller;
  }

  testWidgets("opens the Details sheet on a phone", (tester) async {
    final controller = await show(tester, touch: true);
    expect(find.text("About bravo"), findsNothing);
    expect(controller.showDetails("two"), isTrue);
    await settle(tester);
    expect(
      find.byKey(const ValueKey("library-details-heading")),
      findsOneWidget,
    );
    expect(find.text("About bravo"), findsOneWidget);
    // Closed, it stays closed.
    await tester.tap(find.byKey(const ValueKey("details-drag-handle")));
    await settle(tester);
    expect(find.text("About bravo"), findsNothing);
  });

  testWidgets("selects the episode, and unfolds the Details panel", (
    tester,
  ) async {
    final controller = await show(
      tester,
      touch: false,
      settings: const LibraryViewSettings(
        sourceId: "p",
        coverCollapsed: true,
      ),
    );
    double shown() => tester.getSize(find.byType(AnimatedAlign)).height;
    expect(controller.showDetails("two"), isTrue);
    await settle(tester);
    expect(find.textContaining(l10n.mlDetails), findsOneWidget);
    expect(find.text("About bravo"), findsOneWidget);
    expect(shown(), greaterThan(0));
    // An open panel is left open.
    expect(controller.showDetails("one"), isTrue);
    await settle(tester);
    expect(find.text("About alpha"), findsOneWidget);
    expect(shown(), greaterThan(0));
  });

  testWidgets("says no to what it does not list", (tester) async {
    final controller = await show(tester, touch: false);
    expect(controller.showDetails("elsewhere"), isFalse);
  });

  testWidgets("says no outside a podcast view", (tester) async {
    final controller = await show(tester, touch: false, podcast: false);
    expect(controller.showDetails("two"), isFalse);
  });

  test("says no with no view", () {
    expect(LibraryViewController().showDetails("two"), isFalse);
  });
}
