import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_toolbar.dart";
import "package:amped_library_browser/src/screens/panel_look_row.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));

  Future<void> show(
    WidgetTester tester,
    List<TrackTags> tracks,
    LibrarySource Function(MediaLibrary library) source, {
    required String layout,
    LibrarySourceKind kind = LibrarySourceKind.videos,
    Map<String, PanelLook> looks = const {},
    bool albumArtwork = false,
    bool podcastArtwork = false,
    bool bookArtwork = false,
    double width = 1000,
  }) async {
    final library = MediaLibrary.videos();
    await library.fill((add, _) async => add(tracks));
    await tester.pumpWidget(
      Localizations(
        locale: const Locale("en"),
        delegates: LibraryBrowserLocalizations.localizationsDelegates,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(size: Size(width, 600)),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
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
                  settings: LibraryViewSettings(
                    panelLooks: looks,
                    albumArtwork: albumArtwork,
                    podcastArtwork: podcastArtwork,
                    bookArtwork: bookArtwork,
                  ),
                  colors: const PlEditConfig(),
                  localizations: l,
                  onPlay: (_) {},
                  onEnqueue: (_) {},
                  onAddMedia: () {},
                  onContextMenu: (_) {},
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

  const movies = [
    TrackTags("/v/a", title: "Heat", year: 1995),
    TrackTags("/v/b", title: "Alien", year: 1979),
  ];
  const episodes = [
    TrackTags(
      "/e/1",
      artist: "Severance",
      album: "Season 1",
      title: "Good News",
      discNumber: 1,
      trackNumber: 3,
    ),
    TrackTags(
      "/e/2",
      artist: "Severance",
      album: "Season 2",
      title: "Hello",
      discNumber: 2,
      trackNumber: 1,
    ),
    TrackTags(
      "/e/3",
      artist: "Andor",
      album: "Season 1",
      title: "Kassa",
      discNumber: 1,
      trackNumber: 1,
    ),
  ];
  LibrarySource movieSource(MediaLibrary lib) =>
      LibrarySource(id: "m", label: "Src", library: lib, movies: true);
  LibrarySource showSource(MediaLibrary lib) =>
      LibrarySource(id: "t", label: "Src", library: lib, shows: true);
  const podcastEpisodes = [
    TrackTags("/p/1", album: "Severance", title: "Good News", trackNumber: 1),
    TrackTags("/p/2", album: "Severance", title: "Hello", trackNumber: 2),
    TrackTags("/p/3", album: "Andor", title: "Kassa", trackNumber: 1),
  ];
  LibrarySource podcastSource(MediaLibrary lib) =>
      LibrarySource(id: "p", label: "Src", library: lib, podcast: true);
  const bookParts = [
    TrackTags(
      "/b/1",
      artist: "Ann",
      series: "Saga",
      album: "Beta",
      title: "Part 1",
      trackNumber: 1,
    ),
    TrackTags(
      "/b/2",
      artist: "Ann",
      series: "Saga",
      album: "Beta",
      title: "Part 2",
      trackNumber: 2,
    ),
    TrackTags("/b/3", artist: "Ann", album: "Alpha", title: "Only"),
    TrackTags("/b/4", artist: "Bo", album: "Gamma", title: "Solo"),
  ];
  LibrarySource bookSource(MediaLibrary lib) => LibrarySource(
    id: "b",
    label: "Src",
    library: lib,
    podcast: true,
    audiobooks: true,
  );

  group("the stored looks", () {
    test("every panel is a list until it is chosen", () {
      const settings = LibraryViewSettings();
      for (final key in PanelKeys.all) {
        expect(settings.lookOf(key), PanelLook.list);
      }
    });

    test("the music artwork switch still puts covers in the music panels", () {
      const settings = LibraryViewSettings(albumArtwork: true);
      expect(settings.lookOf(PanelKeys.musicArtists), PanelLook.listCovers);
      expect(settings.lookOf(PanelKeys.musicAlbums), PanelLook.listCovers);
      expect(settings.lookOf(PanelKeys.movies), PanelLook.list);
      expect(
        settings
            .withPanelLook(PanelKeys.musicAlbums, PanelLook.list)
            .lookOf(PanelKeys.musicAlbums),
        PanelLook.list,
      );
    });

    test("the podcast artwork switch still covers the podcast list", () {
      const settings = LibraryViewSettings(podcastArtwork: true);
      expect(settings.lookOf(PanelKeys.podcasts), PanelLook.listCovers);
      expect(settings.lookOf(PanelKeys.books), PanelLook.list);
      expect(
        settings
            .withPanelLook(PanelKeys.podcasts, PanelLook.list)
            .lookOf(PanelKeys.podcasts),
        PanelLook.list,
      );
    });

    test("the book artwork switch still covers the book panels", () {
      const settings = LibraryViewSettings(bookArtwork: true);
      expect(settings.lookOf(PanelKeys.bookAuthors), PanelLook.listCovers);
      expect(settings.lookOf(PanelKeys.bookSeries), PanelLook.listCovers);
      expect(settings.lookOf(PanelKeys.books), PanelLook.listCovers);
      expect(settings.lookOf(PanelKeys.podcasts), PanelLook.list);
    });

    test("they are saved and read back, and unknown ones dropped", () async {
      final store = MemoryKeyValueStore();
      await const LibraryViewSettings()
          .withPanelLook(PanelKeys.movies, PanelLook.covers)
          .withPanelLook(PanelKeys.shows, PanelLook.listCovers)
          .save(store);
      final loaded = LibraryViewSettings.load(store);
      expect(loaded.lookOf(PanelKeys.movies), PanelLook.covers);
      expect(loaded.lookOf(PanelKeys.shows), PanelLook.listCovers);
      expect(loaded.lookOf(PanelKeys.seasons), PanelLook.list);
      await store.setString(
        "amped.library_view",
        '{"panelLooks":{"movies.movies":"nonsense","bogus":"covers",'
            '"shows.seasons":"covers"}}',
      );
      final odd = LibraryViewSettings.load(store);
      expect(odd.panelLooks, {PanelKeys.seasons: PanelLook.covers});
    });
  });

  group("the preferences", () {
    testWidgets("choose a look for each panel", (tester) async {
      LibraryViewSettings current = const LibraryViewSettings();
      final groups = mediaLibraryPreferences(
        settings: () => current,
        onChange: (edit) => current = edit(current),
        localizations: l,
        platform: PreferencePlatform.desktop,
      );
      final covers = groups.firstWhere((g) => g.id == "covers");
      expect(covers.items, hasLength(PanelKeys.all.length));
      late PanelLookRow movies;
      await tester.pumpWidget(
        Builder(
          builder: (context) {
            movies = (covers.items.first as PreferenceCustom).builder(
              context,
            ) as PanelLookRow;
            return const SizedBox();
          },
        ),
      );
      expect(movies.value, PanelLook.list);
      movies.onChanged(PanelLook.covers);
      expect(current.lookOf(PanelKeys.movies), PanelLook.covers);
    });
  });

  group("movies", () {
    testWidgets("are a plain table by default", (tester) async {
      await show(tester, movies, movieSource, layout: "tracks");
      expect(find.byType(CoverGrid), findsNothing);
    });

    testWidgets("can be only covers, with no panels", (tester) async {
      await show(
        tester,
        movies,
        movieSource,
        layout: "tracks",
        looks: {PanelKeys.movies: PanelLook.covers},
      );
      expect(find.byType(CoverGrid), findsOneWidget);
      expect(find.byKey(const ValueKey("/v/a")), findsOneWidget);
      expect(find.text("Alien"), findsOneWidget);
    });

    testWidgets("can have a cover before each title", (tester) async {
      await show(
        tester,
        movies,
        movieSource,
        layout: "tracks",
        looks: {PanelKeys.movies: PanelLook.listCovers},
      );
      expect(find.byType(CoverGrid), findsNothing);
      expect(find.byKey(const ValueKey("row-cover:/v/a")), findsOneWidget);
    });
  });

  group("shows", () {
    testWidgets("keep plain lists by default", (tester) async {
      await show(tester, episodes, showSource, layout: "split");
      expect(find.byType(CoverGrid), findsNothing);
      expect(
        find.byKey(const ValueKey("pane-cover:artist:Andor")),
        findsNothing,
      );
    });

    testWidgets("can have covers in the show panel and a list of seasons", (
      tester,
    ) async {
      await show(
        tester,
        episodes,
        showSource,
        layout: "split",
        looks: {PanelKeys.shows: PanelLook.covers},
      );
      expect(find.byType(CoverGrid), findsOneWidget);
      expect(find.byKey(const ValueKey("artist:Andor")), findsOneWidget);
      // The seasons are still a list: their heading is there.
      expect(find.text("Season"), findsWidgets);
    });

    testWidgets("can have covers in both panels", (tester) async {
      await show(
        tester,
        episodes,
        showSource,
        layout: "split",
        looks: {
          PanelKeys.shows: PanelLook.covers,
          PanelKeys.seasons: PanelLook.covers,
        },
      );
      expect(find.byType(CoverGrid), findsNWidgets(2));
    });

    testWidgets("can have a cover before each show, with a placeholder", (
      tester,
    ) async {
      await show(
        tester,
        episodes,
        showSource,
        layout: "split",
        looks: {PanelKeys.shows: PanelLook.listCovers},
      );
      expect(find.byType(CoverGrid), findsNothing);
      expect(
        find.byKey(const ValueKey("pane-cover:artist:Andor")),
        findsOneWidget,
      );
    });

    testWidgets("can list the episodes as covers", (tester) async {
      await show(
        tester,
        episodes,
        showSource,
        layout: "split",
        looks: {PanelKeys.episodes: PanelLook.covers},
      );
      expect(find.byType(CoverGrid), findsOneWidget);
      expect(find.byKey(const ValueKey("episode:/e/1")), findsOneWidget);
    });
  });

  group("the cover size control", () {
    final control = find.byKey(const ValueKey("cover-size"));

    testWidgets("is one button, with no arrows on the layouts", (tester) async {
      await show(tester, movies, movieSource, layout: "covers");
      expect(control, findsOneWidget);
      expect(
        find.byKey(const ValueKey("cover-size-toggle:covers")),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey("layout-button:coversOnly")));
      await tester.pump(const Duration(milliseconds: 400));
      expect(control, findsOneWidget);
    });

    testWidgets("is gone where nothing shows covers", (tester) async {
      await show(tester, movies, movieSource, layout: "tracks");
      expect(control, findsNothing);
    });

    testWidgets("is there for a list shown as covers", (tester) async {
      await show(
        tester,
        movies,
        movieSource,
        layout: "tracks",
        looks: {PanelKeys.movies: PanelLook.covers},
      );
      expect(control, findsOneWidget);
    });

    testWidgets("follows the panels a layout has", (tester) async {
      await show(
        tester,
        episodes,
        showSource,
        layout: "split",
        looks: {PanelKeys.shows: PanelLook.covers},
      );
      expect(control, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey("layout-button:tracks")));
      await tester.pump(const Duration(milliseconds: 400));
      expect(control, findsNothing);
    });

    testWidgets("is there for a grid of podcasts", (tester) async {
      await show(
        tester,
        podcastEpisodes,
        podcastSource,
        kind: LibrarySourceKind.podcasts,
        layout: "browser",
        looks: {PanelKeys.podcasts: PanelLook.covers},
      );
      expect(control, findsOneWidget);
    });

    testWidgets("is not there for row pictures", (tester) async {
      await show(
        tester,
        podcastEpisodes,
        podcastSource,
        kind: LibrarySourceKind.podcasts,
        layout: "browser",
        looks: {PanelKeys.podcasts: PanelLook.listCovers},
      );
      expect(control, findsNothing);
    });

    testWidgets("is there for a book panel shown as covers", (tester) async {
      await show(
        tester,
        bookParts,
        bookSource,
        kind: LibrarySourceKind.audiobooks,
        layout: "split",
        looks: {PanelKeys.bookAuthors: PanelLook.covers},
        width: 1200,
      );
      expect(find.byType(CoverGrid), findsOneWidget);
      expect(control, findsOneWidget);
    });

    testWidgets("is set with the arrow keys", (tester) async {
      await show(tester, movies, movieSource, layout: "covers");
      await tester.tap(control);
      await tester.pump(const Duration(milliseconds: 400));
      final slider = find.byType(SizeSlider);
      final before = tester.widget<SizeSlider>(slider).value;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<SizeSlider>(slider).value, before + 8);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 400));
      expect(slider, findsNothing);
    });
  });

  group("podcasts", () {
    testWidgets("are a plain list by default", (tester) async {
      await show(
        tester,
        podcastEpisodes,
        podcastSource,
        kind: LibrarySourceKind.podcasts,
        layout: "browser",
      );
      expect(find.byType(CoverGrid), findsNothing);
      expect(
        find.byKey(const ValueKey("pane-cover:podcast:Severance")),
        findsNothing,
      );
    });

    testWidgets("can have a cover before each podcast", (tester) async {
      await show(
        tester,
        podcastEpisodes,
        podcastSource,
        kind: LibrarySourceKind.podcasts,
        layout: "browser",
        looks: {PanelKeys.podcasts: PanelLook.listCovers},
      );
      expect(find.byType(CoverGrid), findsNothing);
      expect(
        find.byKey(const ValueKey("pane-cover:podcast:Severance")),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey("pane-cover:podcast:Andor")),
        findsOneWidget,
      );
    });

    testWidgets("can be a grid of covers", (tester) async {
      await show(
        tester,
        podcastEpisodes,
        podcastSource,
        kind: LibrarySourceKind.podcasts,
        layout: "browser",
        looks: {PanelKeys.podcasts: PanelLook.covers},
      );
      expect(find.byType(CoverGrid), findsOneWidget);
      expect(find.byKey(const ValueKey("Severance")), findsOneWidget);
      expect(find.byKey(const ValueKey("Andor")), findsOneWidget);
    });

    testWidgets("the artwork switch still puts covers in the list", (
      tester,
    ) async {
      await show(
        tester,
        podcastEpisodes,
        podcastSource,
        kind: LibrarySourceKind.podcasts,
        layout: "browser",
        podcastArtwork: true,
      );
      expect(find.byType(CoverGrid), findsNothing);
      expect(
        find.byKey(const ValueKey("pane-cover:podcast:Severance")),
        findsOneWidget,
      );
    });
  });

  group("audiobooks", () {
    testWidgets("are plain panels by default", (tester) async {
      await show(
        tester,
        bookParts,
        bookSource,
        kind: LibrarySourceKind.audiobooks,
        layout: "split",
        width: 1200,
      );
      expect(find.byType(CoverGrid), findsNothing);
      expect(
        find.byKey(const ValueKey("pane-cover:author:Ann")),
        findsNothing,
      );
    });

    testWidgets("can have covers before the authors, series and books", (
      tester,
    ) async {
      await show(
        tester,
        bookParts,
        bookSource,
        kind: LibrarySourceKind.audiobooks,
        layout: "split",
        width: 1200,
        looks: {
          PanelKeys.bookAuthors: PanelLook.listCovers,
          PanelKeys.bookSeries: PanelLook.listCovers,
          PanelKeys.books: PanelLook.listCovers,
        },
      );
      expect(find.byType(CoverGrid), findsNothing);
      expect(
        find.byKey(const ValueKey("pane-cover:author:Ann")),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey("pane-cover:author:Bo")),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey("pane-cover:series:Saga")),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey("pane-cover:book:Gamma")),
        findsOneWidget,
      );
    });

    testWidgets("can show the authors as a grid of covers", (tester) async {
      await show(
        tester,
        bookParts,
        bookSource,
        kind: LibrarySourceKind.audiobooks,
        layout: "split",
        width: 1200,
        looks: {PanelKeys.bookAuthors: PanelLook.covers},
      );
      expect(find.byType(CoverGrid), findsOneWidget);
      expect(find.byKey(const ValueKey("author:Ann")), findsOneWidget);
      expect(find.byKey(const ValueKey("author:Bo")), findsOneWidget);
    });

    testWidgets("can show the series and the books as grids too", (
      tester,
    ) async {
      await show(
        tester,
        bookParts,
        bookSource,
        kind: LibrarySourceKind.audiobooks,
        layout: "split",
        width: 1200,
        looks: {
          PanelKeys.bookSeries: PanelLook.covers,
          PanelKeys.books: PanelLook.covers,
        },
      );
      expect(find.byType(CoverGrid), findsNWidgets(2));
      expect(find.byKey(const ValueKey("series:Saga")), findsOneWidget);
      expect(find.byKey(const ValueKey("book:Alpha")), findsOneWidget);
      expect(find.byKey(const ValueKey("book:Gamma")), findsOneWidget);
    });

    testWidgets("the artwork switch still puts covers in the panels", (
      tester,
    ) async {
      await show(
        tester,
        bookParts,
        bookSource,
        kind: LibrarySourceKind.audiobooks,
        layout: "split",
        width: 1200,
        bookArtwork: true,
      );
      expect(find.byType(CoverGrid), findsNothing);
      expect(
        find.byKey(const ValueKey("pane-cover:author:Ann")),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey("pane-cover:series:Saga")),
        findsOneWidget,
      );
    });
  });
}
