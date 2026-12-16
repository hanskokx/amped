import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_add_tracks.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));
  late List<List<String>> played;
  late List<List<String>> enqueued;
  late List<({int id, List<int> indices})> removed;
  late List<({int id, List<String> paths})> added;
  late List<int> addQueue;
  late List<({int id, List<int> indices, int to})> moved;

  Future<void> pump(
    WidgetTester tester, {
    required Finder Function() section,
    PlayStats? stats,
    SavedPlaylists? saved,
  }) async {
    played = [];
    enqueued = [];
    removed = [];
    added = [];
    addQueue = [];
    moved = [];
    final library = MediaLibrary();
    await library.fill(
      (add, _) async => add(const [
        TrackTags("/m/one.mp3", artist: "Ann", title: "One", album: "A"),
        TrackTags("/m/two.mp3", artist: "Bob", title: "Two", album: "B"),
      ]),
    );
    tester.view.physicalSize = const Size(2100, 2400);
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
            playlists: saved,
            playStats: stats,
            library: library,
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
            onPlay: played.add,
            onEnqueue: enqueued.add,
            onAddMedia: () {},
            onContextMenu: (_) {},
            onRemoveFromPlaylist: (id, indices) =>
                removed.add((id: id, indices: indices)),
            onAddPathsToPlaylist: (id, paths) =>
                added.add((id: id, paths: paths)),
            onAddToPlaylist: addQueue.add,
            onMoveInPlaylist: (id, indices, to) =>
                moved.add((id: id, indices: indices, to: to)),
          ),
        ),
      ),
    );
    await tester.tap(section());
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets("a saved playlist's bar plays, enqueues, adds and removes", (
    tester,
  ) async {
    final saved = SavedPlaylists();
    addTearDown(saved.dispose);
    await saved.open(MemoryTagCache());
    final road = await saved.create("Road trip", const [
      SavedPlaylistItem("/m/one.mp3", title: "Ann - One"),
      SavedPlaylistItem("/m/two.mp3", title: "Bob - Two"),
    ]);
    await pump(
      tester,
      saved: saved,
      section: () => find.byKey(const ValueKey("section:$playlistsSectionId")),
    );
    expect(find.text(l.mlTrackCount(2)), findsOneWidget);
    // With nothing selected, the bar acts on the whole playlist.
    await tester.tap(find.byKey(const ValueKey("playlists-play")));
    await tester.pump();
    expect(played.single, ["/m/one.mp3", "/m/two.mp3"]);
    await tester.tap(find.byKey(const ValueKey("playlists-enqueue")));
    await tester.pump();
    expect(enqueued.single, ["/m/one.mp3", "/m/two.mp3"]);
    // Nothing selected: nothing to remove.
    await tester.tap(
      find.byKey(const ValueKey("playlist-remove")),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(removed, isEmpty);
    // Select the second track: the bar acts on it alone.
    await tester.tap(find.text("Two"));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l.mlSelectedTrackCount(1)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey("playlists-play")));
    await tester.pump();
    expect(played.last, ["/m/two.mp3"]);
    await tester.ensureVisible(find.byKey(const ValueKey("playlist-remove")));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey("playlist-remove")));
    await tester.pump(const Duration(seconds: 1));
    expect(removed.single.id, road.id);
    expect(removed.single.indices, [1]);
    expect(find.text(l.mlTrackCount(2)), findsOneWidget);
  });

  testWidgets("the Add button of a saved playlist offers the library", (
    tester,
  ) async {
    final saved = SavedPlaylists();
    addTearDown(saved.dispose);
    await saved.open(MemoryTagCache());
    final road = await saved.create("Road trip", const [
      SavedPlaylistItem("/m/one.mp3", title: "Ann - One"),
    ]);
    await pump(
      tester,
      saved: saved,
      section: () => find.byKey(const ValueKey("section:$playlistsSectionId")),
    );
    await tester.tap(find.byKey(const ValueKey("playlist-add")));
    await tester.pumpAndSettle();
    expect(find.byType(AddTracksSheet), findsOneWidget);
    expect(road.name, "Road trip");
  });

  testWidgets("the play statistics list the most played, and select a row", (
    tester,
  ) async {
    final stats = PlayStats(() => null);
    addTearDown(stats.dispose);
    await stats.record(
      "/m/one.mp3",
      PlayKind.music,
      title: "One",
      artist: "Ann",
    );
    await stats.record(
      "/m/one.mp3",
      PlayKind.music,
      title: "One",
      artist: "Ann",
    );
    await stats.record(
      "/m/two.mp3",
      PlayKind.music,
      title: "Two",
      artist: "Bob",
    );
    await pump(
      tester,
      stats: stats,
      section: () => find.byKey(const ValueKey("section:$statisticsSectionId")),
    );
    expect(find.text("One"), findsOneWidget);
    expect(find.text("Ann"), findsOneWidget);
    expect(find.text(l10n.mlStatsPlays(2)), findsOneWidget);
    expect(find.text(l.mlTrackCount(2)), findsOneWidget);
    await tester.tap(find.text("Two"));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey("library-play")));
    await tester.pump();
    expect(played.single, ["/m/two.mp3"]);
  });

  testWidgets("a statistics list with nothing played says so", (tester) async {
    final stats = PlayStats(() => null);
    addTearDown(stats.dispose);
    await pump(
      tester,
      stats: stats,
      section: () => find.byKey(const ValueKey("section:$statisticsSectionId")),
    );
    expect(find.text(l10n.mlStatsNothingPlayed), findsOneWidget);
  });
}
