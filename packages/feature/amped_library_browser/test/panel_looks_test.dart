import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_columns.dart";
import "package:amped_library_browser/src/screens/media_library_page.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));

  Future<void> show(
    WidgetTester tester,
    List<TrackTags> tracks,
    LibrarySource Function(MediaLibrary library) source, {
    required String layout,
    Map<String, PanelLook> looks = const {},
    bool albumArtwork = false,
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
                      kind: LibrarySourceKind.videos,
                      sources: [source(library)],
                    ),
                  ],
                  settings: LibraryViewSettings(
                    panelLooks: looks,
                    albumArtwork: albumArtwork,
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
    test("choose a look for each panel", () {
      LibraryViewSettings current = const LibraryViewSettings();
      final groups = mediaLibraryPreferences(
        settings: () => current,
        onChange: (edit) => current = edit(current),
        localizations: l,
        platform: PreferencePlatform.desktop,
      );
      final covers = groups.firstWhere((g) => g.id == "covers");
      expect(covers.items, hasLength(PanelKeys.all.length));
      final movies = covers.items.first as PreferenceChoice<PanelLook>;
      expect(movies.value, PanelLook.list);
      movies.pick(PanelLook.covers);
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
}
