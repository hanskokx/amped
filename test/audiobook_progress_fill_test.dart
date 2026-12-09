import "package:amped/src/library/library_sources.dart";
import "package:amped/src/library/library_view.dart";
import "package:amped/src/library/media_library.dart";
import "package:amped/src/player/tag_cache.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));

  Future<void> pump(WidgetTester tester, {required bool audiobooks}) async {
    final library = MediaLibrary();
    await library.fill(
      (add, _) async => add([
        const TrackTags(
          "done",
          album: "Book",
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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LibraryView(
            touch: true,
            sourcesOnTop: true,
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
}
