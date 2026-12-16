import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_browser.dart";
import "package:amped_library_browser/src/screens/library_view_chrome.dart";
import "package:amped_library_browser/src/screens/library_view_layouts.dart";
import "package:amped_library_browser/src/screens/library_view_music_body.dart";
import "package:amped_library_browser/src/screens/library_view_split.dart";
import "package:amped_library_browser/src/screens/library_view_toolbar.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "fake_host.dart";

void main() {
  final localizations = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));
  late ClassicSkinData skin;

  setUpAll(() async => skin = await testSkin());

  LibraryView viewOf() => LibraryView(
    library: MediaLibrary(),
    settings: const LibraryViewSettings(),
    skin: skin,
    colors: skin.pledit,
    localizations: localizations,
    onPlay: (_) {},
    onEnqueue: (_) {},
    onAddMedia: () {},
    onContextMenu: (_) {},
  );

  const tracks = [
    TrackTags("/m/a.mp3", title: "A"),
    TrackTags("/m/b.mp3", title: "B"),
  ];

  /// What the layouts are made of, with the room they have: panes that are
  /// only labeled, so what is checked is how they are put together.
  PaneKit kitOf(
    FakeHost host, {
    required double width,
    MusicLayout layout = MusicLayout.browser,
    List<String> artists = const [],
    List<String> albums = const [],
    bool hasAlbums = false,
    List<PanelSpec>? panels,
    List<({String id, List<BrowserRow> rows})>? drilled,
  }) {
    final constraints = BoxConstraints.tight(Size(width, 400));
    return PaneKit(
      rows: MusicRows(
        library: MediaLibrary(),
        source: null,
        layout: layout,
        isMovies: false,
        video: false,
        tracks: tracks,
        paths: [for (final t in tracks) t.path],
        target: const [],
        scanStatus: const SizedBox.shrink(),
        dateOf: (_) => null,
        everything: tracks,
        dates: const {},
      ),
      constraints: constraints,
      widest: width - 120,
      browserWidth: 150,
      content: const Text("tracks pane"),
      splitPanels: panels,
      pagedLabels: (a, b, c) =>
          host.sourcesOnTop && width < 600 ? [a, b, c] : null,
      browserPane: const Text("browser pane"),
      drillPane: (id, rows) {
        drilled?.add((id: id, rows: rows));
        return Text("drill $id");
      },
      drillArtists: artists,
      drillAlbums: albums,
      drillHasAlbums: hasAlbums,
    );
  }

  Future<void> show(WidgetTester tester, Widget layout, double width) =>
      tester.pumpWidget(
        Localizations(
          locale: const Locale("en"),
          delegates: LibraryBrowserLocalizations.localizationsDelegates,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: MediaQueryData(size: Size(width, 400)),
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(width: width, height: 400, child: layout),
              ),
            ),
          ),
        ),
      );

  group("the browser layout", () {
    testWidgets("puts the browser beside the tracks, at its width", (
      tester,
    ) async {
      final host = FakeHost(viewOf());
      await show(
        tester,
        BrowserLayout(host: host, kit: kitOf(host, width: 800)),
        800,
      );

      expect(tester.getSize(find.text("browser pane")).width, 150);
      expect(
        tester.getTopLeft(find.text("tracks pane")).dx,
        greaterThan(tester.getTopLeft(find.text("browser pane")).dx + 150),
      );
      expect(host.pagedViews, isEmpty);
    });

    testWidgets("hands the divider's drags to the window, with the room", (
      tester,
    ) async {
      final host = FakeHost(viewOf());
      await show(
        tester,
        BrowserLayout(host: host, kit: kitOf(host, width: 800)),
        800,
      );

      await tester.drag(find.byType(PaneDivider), const Offset(40, 0));

      expect(host.drags, isNotEmpty);
      expect(host.drags.first.widest, 680);
      expect(
        host.drags.fold<double>(0, (sum, d) => sum + d.dx),
        closeTo(40, 1),
      );
    });

    testWidgets("pages the browser and the tracks when narrow and on top", (
      tester,
    ) async {
      final host = FakeHost(viewOf(), sourcesOnTop: true);
      host.picks.artists = {"Artist"};
      await show(
        tester,
        BrowserLayout(host: host, kit: kitOf(host, width: 400)),
        400,
      );

      expect(host.pagedViews, hasLength(1));
      expect(host.pagedViews.single.labels, [
        "Artist",
        localizations.mlTrackCount(2),
      ]);
      expect(host.pagedViews.single.pages, hasLength(2));
    });

    testWidgets("stays side by side when narrow but not on a phone", (
      tester,
    ) async {
      final host = FakeHost(viewOf());
      await show(
        tester,
        BrowserLayout(host: host, kit: kitOf(host, width: 400)),
        400,
      );

      expect(host.pagedViews, isEmpty);
      expect(find.byType(PaneDivider), findsOneWidget);
    });
  });

  group("the music covers layout", () {
    testWidgets("lays artists, albums and tracks out in 2:2:3", (tester) async {
      final host = FakeHost(viewOf());
      await show(
        tester,
        MusicCoversLayout(host: host, kit: kitOf(host, width: 800)),
        800,
      );

      expect(host.grids, ["artistCovers", "albumCovers"]);
      expect(host.columns.single.flex, [2, 2, 3]);
      expect(find.text("tracks pane"), findsOneWidget);
    });

    testWidgets("leaves the albums out for a source without any", (
      tester,
    ) async {
      final host = FakeHost(viewOf(), hasAlbumGrid: false);
      await show(
        tester,
        MusicCoversLayout(host: host, kit: kitOf(host, width: 800)),
        800,
      );

      expect(host.grids, ["artistCovers"]);
      expect(find.text("tracks pane"), findsOneWidget);
    });

    testWidgets("heads the pages with what is picked when paged", (
      tester,
    ) async {
      final host = FakeHost(viewOf(), sourcesOnTop: true);
      host.picks
        ..artists = {"Artist"}
        ..albums = {"Album"};
      await show(
        tester,
        MusicCoversLayout(host: host, kit: kitOf(host, width: 400)),
        400,
      );

      expect(host.columns.single.labels, [
        "Artist",
        "Album",
        localizations.mlTrackCount(2),
      ]);
    });
  });

  group("the show covers layout", () {
    testWidgets("lays shows, seasons and episodes out as covers", (
      tester,
    ) async {
      final host = FakeHost(viewOf());
      await show(
        tester,
        ShowCoversLayout(host: host, kit: kitOf(host, width: 800)),
        800,
      );

      expect(host.grids, ["showCovers", "seasonCovers", "episodeCovers"]);
      expect(host.columns.single.labels, isNull);
    });

    testWidgets("heads the pages as show, season and episodes", (tester) async {
      final host = FakeHost(viewOf(), sourcesOnTop: true);
      await show(
        tester,
        ShowCoversLayout(host: host, kit: kitOf(host, width: 400)),
        400,
      );

      expect(host.columns.single.labels, [
        l10n.mlColumnShow,
        l10n.mlColumnSeasons,
        l10n.mlColumnEpisodes,
      ]);
    });
  });

  group("the drill-down layout", () {
    const library = [
      TrackTags("/m/a1.mp3", artist: "Ann", album: "One"),
      TrackTags("/m/a2.mp3", artist: "Ann", album: "Two"),
      TrackTags("/m/b1.mp3", artist: "Bo", album: "One"),
    ];

    Future<
      ({
        FakeHost host,
        List<({String id, List<BrowserRow> rows})> drilled,
      })
    >
    drill(
      WidgetTester tester, {
      bool hasAlbums = true,
      bool onTop = false,
    }) async {
      final host = FakeHost(viewOf(), sourcesOnTop: onTop);
      final drilled = <({String id, List<BrowserRow> rows})>[];
      final kit = kitOf(
        host,
        width: 800,
        artists: const ["Ann", "Bo"],
        albums: const ["One", "Two", "One"],
        hasAlbums: hasAlbums,
        drilled: drilled,
      );
      await show(tester, DrillLayout(host: host, kit: kit), 800);
      return (host: host, drilled: drilled);
    }

    testWidgets("lists the artists under 'all', then the albums", (
      tester,
    ) async {
      final shown = await drill(tester);

      expect(shown.drilled.map((d) => d.id), ["artists", "albums"]);
      expect(shown.drilled.first.rows.map((r) => r.text), [
        localizations.mlAllArtists,
        "Ann",
        "Bo",
      ]);
      // Albums are listed once each.
      expect(shown.drilled.last.rows.map((r) => r.text), [
        l10n.mlAllAlbums,
        "One",
        "Two",
      ]);
      expect(shown.drilled.first.rows.first.selected, isTrue);
      expect(shown.host.columns.single.flex, [2, 2, 3]);
    });

    testWidgets("has no albums list for a source without albums", (
      tester,
    ) async {
      final shown = await drill(tester, hasAlbums: false);

      expect(shown.drilled.map((d) => d.id), ["artists"]);
    });

    testWidgets("picking an artist moves on to the next page", (tester) async {
      final shown = await drill(tester);

      shown.drilled.first.rows[1].onTap();

      expect(shown.host.picks.artists, {"Ann"});
      expect(shown.host.asked, ["nextPage"]);
    });

    testWidgets("picking 'all' goes back to the tracks", (tester) async {
      final shown = await drill(tester);
      shown.host.picks.artists = {"Ann"};

      shown.drilled.first.rows.first.onTap();

      expect(shown.host.picks.artists, isEmpty);
      expect(shown.host.asked, ["showTracks"]);
    });

    testWidgets("an album pick leaves the artists as they are", (tester) async {
      final shown = await drill(tester);
      shown.host.picks.artists = {"Bo"};

      shown.drilled.last.rows[2].onTap();

      expect(shown.host.picks.artists, {"Bo"});
      expect(shown.host.picks.albums, {"Two"});
      expect(shown.host.asked, ["nextPage"]);
    });

    testWidgets("the menu of an artist picks it and covers its tracks", (
      tester,
    ) async {
      final host = FakeHost(viewOf());
      final drilled = <({String id, List<BrowserRow> rows})>[];
      final kit = PaneKit(
        rows: kitOf(host, width: 800).rows,
        constraints: BoxConstraints.tight(const Size(800, 400)),
        widest: 680,
        browserWidth: 150,
        content: const Text("tracks pane"),
        splitPanels: null,
        pagedLabels: (a, b, c) => null,
        browserPane: const SizedBox.shrink(),
        drillPane: (id, rows) {
          drilled.add((id: id, rows: rows));
          return Text("drill $id");
        },
        drillArtists: const ["Ann", "Bo"],
        drillAlbums: const [],
        drillHasAlbums: false,
      );
      final withLibrary = PaneKit(
        rows: MusicRows(
          library: MediaLibrary(),
          source: null,
          layout: MusicLayout.drill,
          isMovies: false,
          video: false,
          tracks: library,
          paths: [for (final t in library) t.path],
          target: const [],
          scanStatus: const SizedBox.shrink(),
          dateOf: (_) => null,
          everything: library,
          dates: const {},
        ),
        constraints: kit.constraints,
        widest: kit.widest,
        browserWidth: kit.browserWidth,
        content: kit.content,
        splitPanels: null,
        pagedLabels: kit.pagedLabels,
        browserPane: kit.browserPane,
        drillPane: kit.drillPane,
        drillArtists: kit.drillArtists,
        drillAlbums: kit.drillAlbums,
        drillHasAlbums: false,
      );
      await show(tester, DrillLayout(host: host, kit: withLibrary), 800);

      drilled.first.rows[1].onSecondaryTap!();

      expect(host.picks.artists, {"Ann"});
      expect(host.menus.single, ["/m/a1.mp3", "/m/a2.mp3"]);
    });
  });

  group("the split layouts", () {
    PanelSpec panel(String id) => PanelSpec(
      id: id,
      heading: id,
      counts: const [],
      rows: const [],
      sort: PanelSort.byName,
      onSort: (_) {},
    );

    SplitPanels splitOf(WidgetTester tester) =>
        tester.widget<SplitPanels>(find.byType(SplitPanels));

    testWidgets("music shares its width by what was saved for music", (
      tester,
    ) async {
      final host = FakeHost(viewOf());
      host.viewSettings.splitShares = {
        "music": [0.3, 0.7],
        "movies": [0.6, 0.4],
      };
      final kit = kitOf(
        host,
        width: 800,
        layout: MusicLayout.split,
        panels: [panel("artists"), panel("albums")],
      );
      await show(tester, SplitLayout(host: host, kit: kit), 800);

      expect(splitOf(tester).weights, [0.3, 0.7]);
      expect(find.text("tracks pane"), findsOneWidget);
    });

    testWidgets("a divider moved is saved for the music layout", (
      tester,
    ) async {
      final host = FakeHost(viewOf());
      final kit = kitOf(
        host,
        width: 800,
        layout: MusicLayout.split,
        panels: [panel("artists"), panel("albums")],
      );
      await show(tester, SplitLayout(host: host, kit: kit), 800);

      splitOf(tester).onWeights(0, 100, 400, [50, 50]);

      expect(host.viewSettings.splitShares.keys, ["music"]);
      expect(host.viewSettings.splitShares["music"], [0.75, 0.25]);
    });

    testWidgets("the bar under the panels is saved as a share of the height", (
      tester,
    ) async {
      final host = FakeHost(viewOf());
      final kit = kitOf(
        host,
        width: 800,
        layout: MusicLayout.split,
        panels: [panel("artists"), panel("albums")],
      );
      await show(tester, SplitLayout(host: host, kit: kit), 800);

      splitOf(tester).onMoved(0.2);

      expect(host.viewSettings.splitFraction, closeTo(0.6, 1e-9));
      expect(host.remembered, 1);
    });

    testWidgets("movies use their own shares and a grid of covers", (
      tester,
    ) async {
      final host = FakeHost(viewOf());
      host.viewSettings.splitShares = {
        "music": [0.3, 0.7],
        "movies": [0.6, 0.4],
      };
      final kit = kitOf(
        host,
        width: 800,
        layout: MusicLayout.covers,
        panels: [panel("categories"), panel("lists")],
      );
      await show(tester, MovieCoversLayout(host: host, kit: kit), 800);

      expect(splitOf(tester).weights, [0.6, 0.4]);
      expect(host.grids, ["covers"]);
      expect(find.text("grid covers"), findsOneWidget);

      splitOf(tester).onWeights(0, 100, 400, [50, 50]);
      // 100 of the 400 pixels moves from the second panel to the first.
      final movies = host.viewSettings.splitShares["movies"]!;
      expect(movies[0], closeTo(0.85, 1e-9));
      expect(movies[1], closeTo(0.15, 1e-9));
      expect(host.viewSettings.splitShares["music"], [0.3, 0.7]);
    });
  });
}
