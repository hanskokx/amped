import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  late List<List<String>> played;
  late List<List<String>> menus;

  Future<void> show(
    WidgetTester tester,
    List<TrackTags> tracks,
    LibrarySource Function(MediaLibrary library) source, {
    LibrarySourceKind kind = LibrarySourceKind.videos,
    String layout = "covers",
  }) async {
    played = [];
    menus = [];
    final library = MediaLibrary.videos();
    await library.fill((add, _) async => add(tracks));
    await tester.pumpWidget(
      Localizations(
        locale: const Locale("en"),
        delegates: LibraryBrowserLocalizations.localizationsDelegates,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(1000, 600)),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 1000,
                height: 600,
                child: LibraryView(
                  library: MediaLibrary(),
                  sections: [
                    LibrarySourceSection(
                      id: "s",
                      kind: kind,
                      sources: [source(library)],
                    ),
                  ],
                  colors: const PlEditConfig(),
                  localizations: l,
                  onPlay: played.add,
                  onEnqueue: (_) {},
                  onAddMedia: () {},
                  onContextMenu: menus.add,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("Src"));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(ValueKey("layout-button:$layout")));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Finder tile(String key) => find.byKey(ValueKey(key));

  Future<void> secondary(WidgetTester tester, Finder f) async {
    await tester.tap(f, buttons: kSecondaryButton);
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets("a movie tile plays on double tap and opens its menu", (
    tester,
  ) async {
    await show(
      tester,
      const [
        TrackTags("/v/a", title: "Heat", year: 1995, progress: 1),
        TrackTags("/v/b", title: "Alien", year: 1979),
      ],
      (lib) => LibrarySource(id: "m", label: "Src", library: lib, movies: true),
    );
    expect(find.text("1995"), findsWidgets);
    expect(find.text("✓"), findsOneWidget);
    await tester.tap(tile("/v/a"));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(tile("/v/a"));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(tile("/v/a"));
    await tester.pump(const Duration(milliseconds: 400));
    expect(played, [
      ["/v/a"],
    ]);
    await secondary(tester, tile("/v/b"));
    expect(menus, isNotEmpty);
  });

  final episodes = [
    const TrackTags(
      "/e/1",
      artist: "Severance",
      album: "Season 1",
      title: "Good News",
      discNumber: 1,
      trackNumber: 3,
      progress: 1,
    ),
    const TrackTags(
      "/e/2",
      artist: "Severance",
      album: "Season 2",
      title: "Hello",
      discNumber: 2,
      trackNumber: 1,
    ),
    const TrackTags(
      "/e/3",
      artist: "Andor",
      album: "Season 1",
      title: "Kassa",
      discNumber: 1,
      trackNumber: 1,
    ),
  ];

  testWidgets("show, season and episode tiles pick, play and open menus", (
    tester,
  ) async {
    await show(
      tester,
      episodes,
      (lib) => LibrarySource(id: "s", label: "Src", library: lib, shows: true),
    );
    expect(find.text("S1E3"), findsOneWidget);
    expect(find.text("2 seasons"), findsOneWidget);
    // A menu on an unpicked show picks it first and narrows the seasons.
    await secondary(tester, tile("artist:Severance"));
    expect(menus.last, ["/e/1", "/e/2"]);
    expect(tile("album:Andor\u0000Season 1"), findsNothing);
    await tester.tap(tile("album:Severance\u0000Season 2"));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(tile("album:Severance\u0000Season 2"));
    await tester.pump(const Duration(milliseconds: 400));
    expect(played.last, ["/e/2"]);
    await secondary(tester, tile("album:Severance\u0000Season 2"));
    expect(menus.last, ["/e/2"]);
    await tester.tap(tile("episode:/e/2"));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(tile("episode:/e/2"));
    await tester.pump(const Duration(milliseconds: 400));
    expect(played.last, ["/e/2"]);
    await secondary(tester, tile("episode:/e/2"));
    expect(find.byType(CoverGrid), findsNWidgets(3));
  });

  testWidgets("show episodes split into panels by show and season", (
    tester,
  ) async {
    await show(
      tester,
      episodes,
      (lib) => LibrarySource(id: "s", label: "Src", library: lib, shows: true),
      layout: "split",
    );
    await tester.tap(find.text("Severance").first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("Good News"), findsWidgets);
    expect(find.text("Kassa"), findsNothing);
  });

  final books = [
    const TrackTags(
      "/b/1",
      artist: "Herbert",
      album: "Dune",
      series: "Dune",
      title: "One",
    ),
    const TrackTags(
      "/b/2",
      artist: "Herbert",
      album: "Messiah",
      series: "Dune",
      title: "Two",
    ),
    const TrackTags("/b/3", artist: "Adams", album: "Hitchhiker", title: "H"),
  ];

  for (final layout in ["covers", "split", "browser", "drill", "tracks"]) {
    testWidgets("audiobooks in the $layout layout can be picked and played", (
      tester,
    ) async {
      await show(
        tester,
        books,
        (lib) => LibrarySource(
          id: "b",
          label: "Src",
          library: lib,
          audiobooks: true,
        ),
        kind: LibrarySourceKind.audiobooks,
        layout: layout,
      );
      expect(tester.takeException(), isNull);
      if (layout == "covers") {
        // Picking an author narrows the books to theirs.
        await tester.tap(tile("artist:Herbert"));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tile("album:Adams\u0000Hitchhiker"), findsNothing);
        await secondary(tester, tile("album:Herbert\u0000Messiah"));
        expect(menus.last, ["/b/2"]);
        await tester.tap(tile("album:Herbert\u0000Dune"));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(tile("album:Herbert\u0000Dune"));
        await tester.pump(const Duration(milliseconds: 400));
        expect(played.last, ["/b/1"]);
      }
    });
  }

  final casts = [
    const TrackTags("/p/1", artist: "Show A", album: "Pod A", title: "e1"),
    const TrackTags("/p/2", artist: "Show A", album: "Pod A", title: "e2"),
    const TrackTags("/p/3", artist: "Show B", album: "Pod B", title: "e3"),
  ];

  for (final layout in ["covers", "browser", "tracks"]) {
    testWidgets("podcasts in the $layout layout can be picked and played", (
      tester,
    ) async {
      await show(
        tester,
        casts,
        (lib) =>
            LibrarySource(id: "p", label: "Src", library: lib, podcast: true),
        kind: LibrarySourceKind.podcasts,
        layout: layout,
      );
      expect(tester.takeException(), isNull);
      if (layout == "covers") {
        expect(find.text("Pod A"), findsWidgets);
        await secondary(tester, tile("Pod A"));
        expect(menus.last, ["/p/1", "/p/2"]);
        await tester.tap(tile("Pod B"));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(tile("Pod B"));
        await tester.pump(const Duration(milliseconds: 400));
        expect(played.last, ["/p/3"]);
      }
    });
  }

  testWidgets("music covers pick an album and play the tracks of it", (
    tester,
  ) async {
    await show(
      tester,
      const [
        TrackTags("/m/1", artist: "A", album: "X", title: "t1"),
        TrackTags("/m/2", artist: "A", album: "X", title: "t2"),
        TrackTags("/m/3", artist: "B", album: "Y", title: "t3"),
      ],
      (lib) => LibrarySource(id: "m", label: "Src", library: lib),
      kind: LibrarySourceKind.local,
    );
    await secondary(tester, tile("album:B\u0000Y"));
    expect(menus.last, ["/m/3"]);
    await secondary(tester, tile("artist:A"));
    expect(menus.last, ["/m/1", "/m/2"]);
    // The artist is picked by it: the other artist's album is gone.
    expect(tile("album:B\u0000Y"), findsNothing);
  });
}
