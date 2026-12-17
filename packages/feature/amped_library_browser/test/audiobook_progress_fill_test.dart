import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));

  /// A one pixel PNG, the picture of every podcast.
  final picture = Uint8List.fromList(const [
    0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, //
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
    0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0xf8, 0xcf, 0xc0, 0xf0,
    0x1f, 0x00, 0x05, 0x00, 0x01, 0xff, 0x89, 0x99, 0x3d, 0x1d, 0x00, 0x00,
    0x00, 0x00, 0x49, 0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
  ]);

  Future<void> pump(
    WidgetTester tester, {
    required bool audiobooks,
    LibraryViewSettings settings = const LibraryViewSettings(),
  }) async {
    final library = MediaLibrary();
    await library.fill(
      (add, _) async => add([
        const TrackTags(
          "done",
          album: "Book",
          imageUrl: "http://example.com/book.png",
          title: "One",
          trackNumber: 1,
          progress: 1,
        ),
        TrackTags(
          "half",
          album: "Book",
          title: "Two",
          trackNumber: 2,
          duration: const Duration(hours: 1, minutes: 5, seconds: 9),
          published: DateTime(2024, 1, 12, 8, 30),
          progress: 0.5,
        ),
        const TrackTags("new", album: "Book", title: "Three", trackNumber: 3),
      ]),
    );
    tester.view.physicalSize = const Size(1170, 1800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          LibraryBrowserLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LibraryView(
            touch: true,
            sourcesOnTop: true,
            settings: settings,
            coverProvider: (url) => MemoryImage(picture),
            library: MediaLibrary(),
            sections: [
              LibrarySourceSection(
                id: "podcasts",
                kind: LibrarySourceKind.podcasts,
                sources: [
                  LibrarySource(
                    id: "b",
                    label: "Books",
                    library: library,
                    podcast: true,
                    audiobooks: audiobooks,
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
    await tester.tap(find.text("Books").first);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  double? fill(WidgetTester tester, String path) => tester
      .widgetList<FractionallySizedBox>(
        find.byKey(ValueKey("progress-fill:$path")),
      )
      .firstOrNull
      ?.widthFactor;

  testWidgets("a phone fills an audiobook part as far as it was played", (
    tester,
  ) async {
    await pump(tester, audiobooks: true);
    expect(fill(tester, "done"), 1);
    expect(fill(tester, "half"), 0.5);
    expect(fill(tester, "new"), isNull);
  });

  testWidgets("a phone fills a podcast episode as far as it was played", (
    tester,
  ) async {
    await pump(tester, audiobooks: false);
    expect(fill(tester, "half"), 0.5);
    expect(fill(tester, "new"), isNull);
    // The date and time as the device writes them, the length at the right,
    // and no percentage: the fill says it.
    expect(find.textContaining("Jan 12, 2024, 8:30 AM"), findsOneWidget);
    expect(find.text("1:05:09"), findsOneWidget);
    expect(find.textContaining("%"), findsNothing);
  });

  for (final audiobooks in [false, true]) {
    testWidgets(
      "a phone lists the ${audiobooks ? "parts" : "episodes"} alone, "
      "each with a rounded picture",
      (tester) async {
        await pump(
          tester,
          audiobooks: audiobooks,
          settings: const LibraryViewSettings(
            podcastLayout: MusicLayout.tracks,
            bookLayout: MusicLayout.tracks,
            podcastArtwork: true,
            bookArtwork: true,
          ),
        );
        // No list of books or podcasts, no panels: the rows, with a picture.
        expect(find.text(l10n.mlAllAudiobooks), findsNothing);
        expect(find.text(l10n.mlAllPodcasts), findsNothing);
        expect(find.text("Two"), findsOneWidget);
        expect(find.byType(ClipRRect), findsNWidgets(3));
        expect(find.byType(Image), findsNWidgets(3));
      },
    );
  }
}
