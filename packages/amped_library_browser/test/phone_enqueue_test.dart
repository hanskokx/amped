import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));

  Future<List<List<String>>> pump(
    WidgetTester tester, {
    MusicLayout layout = MusicLayout.drill,
    bool guest = false,
  }) async {
    final enqueued = <List<String>>[];
    final library = MediaLibrary();
    await library.fill(
      (add, _) async => add([
        const TrackTags("a1", artist: "Ann", album: "One", title: "A1"),
        TrackTags(
          "a2",
          artist: guest ? "Cy" : "Ann",
          album: "One",
          title: "A2",
        ),
        const TrackTags("a3", artist: "Ann", album: "One", title: "A3"),
        const TrackTags("b1", artist: "Bob", album: "Two", title: "B1"),
      ]),
    );
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LibraryView(
            touch: true,
            sourcesOnTop: true,
            settings: LibraryViewSettings(musicLayout: layout),
            library: MediaLibrary(),
            sections: [
              LibrarySourceSection(
                id: "music",
                kind: LibrarySourceKind.local,
                sources: [
                  LibrarySource(id: "m", label: "Music", library: library),
                ],
              ),
            ],
            colors: const PlEditConfig(),
            localizations: l,
            onPlay: (_) {},
            onEnqueue: enqueued.add,
            onAddMedia: () {},
            onContextMenu: (_) {},
          ),
        ),
      ),
    );
    await tester.tap(find.text("Music").first);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    return enqueued;
  }

  testWidgets("enqueue after picking an album adds all its tracks", (
    tester,
  ) async {
    final enqueued = await pump(tester);
    // The panes are pages, and the tracks show first: back to the albums.
    await tester.drag(find.text("A1"), const Offset(400, 0));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text("One"));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey("library-enqueue")));
    await tester.pump();
    expect(enqueued.single, ["a1", "a2", "a3"]);
  });

  for (final layout in [MusicLayout.covers, MusicLayout.browser]) {
    testWidgets("${layout.name}: selecting an album, enqueue adds it whole", (
      tester,
    ) async {
      final enqueued = await pump(tester, layout: layout);
      await tester.tap(find.text("Select"));
      await tester.pump();
      await tester.drag(find.text("A1"), const Offset(400, 0));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text("One").first);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const ValueKey("library-enqueue")));
      await tester.pump();
      expect(enqueued.single, ["a1", "a2", "a3"]);
    });
  }

  testWidgets("an album with a guest on a track is enqueued whole", (
    tester,
  ) async {
    final enqueued = await pump(
      tester,
      layout: MusicLayout.covers,
      guest: true,
    );
    await tester.drag(find.text("A1"), const Offset(400, 0));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text("One").first);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey("library-enqueue")));
    await tester.pump();
    expect(enqueued.single, unorderedEquals(["a1", "a2", "a3"]));
  });

  testWidgets("All, on the page of artists, selects every artist", (
    tester,
  ) async {
    final enqueued = await pump(tester);
    await tester.drag(find.text("A1"), const Offset(800, 0));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text("Select"));
    await tester.pump();
    await tester.tap(find.text("Ann"));
    await tester.pump(const Duration(seconds: 1));
    await tester.drag(find.text("Ann").first, const Offset(800, 0));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey("library-select-all")));
    await tester.pump(const Duration(seconds: 1));
    // Both are picked, as the tab says.
    expect(find.text("Ann · Bob"), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey("library-enqueue")));
    await tester.pump();
    expect(enqueued.single, unorderedEquals(["a1", "a2", "a3", "b1"]));
  });
}
