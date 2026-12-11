import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_chrome.dart";
import "package:amped_library_browser/src/screens/library_view_layouts.dart";
import "package:amped_library_browser/src/screens/library_view_music_body.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "fake_host.dart";

void main() {
  final localizations = lookupAppLocalizations(const Locale("en"));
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
      splitPanels: null,
      pagedLabels: (a, b, c) =>
          host.sourcesOnTop && width < 600 ? [a, b, c] : null,
      browserPane: const Text("browser pane"),
      drillPane: (id, rows) => Text("drill $id"),
      drillArtists: const [],
      drillAlbums: const [],
      drillHasAlbums: false,
    );
  }

  Future<void> show(WidgetTester tester, Widget layout, double width) =>
      tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(size: Size(width, 400)),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, height: 400, child: layout),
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
        localizations.mlColumnShow,
        localizations.mlColumnSeasons,
        localizations.mlColumnEpisodes,
      ]);
    });
  });
}
