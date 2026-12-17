import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_media_source/amped_media_source.dart" show SourceLocation;
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));
  final remote = SourceLocation.build("plex-1", "7");

  final played = <List<String>>[];
  final enqueued = <List<String>>[];
  setUp(() {
    played.clear();
    enqueued.clear();
  });

  Future<void> pump(
    WidgetTester tester, {
    required double width,
    bool covers = true,
  }) async {
    final saved = SavedPlaylists();
    addTearDown(saved.dispose);
    await saved.open(MemoryTagCache());
    await saved.create("Road trip", [
      SavedPlaylistItem(remote, title: "Remote one"),
      const SavedPlaylistItem("/music/two.mp3", title: "Local two"),
    ]);
    await saved.create("Other", const []);
    final library = MediaLibrary();
    tester.view.physicalSize = Size(width * 3, 1800);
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
            coverLoader: covers
                ? (path) async => Uint8List.fromList(const [
                    0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, //
                    0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00,
                    0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00,
                    0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
                    0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0xf8,
                    0xcf, 0xc0, 0xf0, 0x1f, 0x00, 0x05, 0x00, 0x01, 0xff,
                    0x89, 0x99, 0x3d, 0x1d, 0x00, 0x00, 0x00, 0x00, 0x49,
                    0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
                  ])
                : null,
            library: library,
            sections: [
              LibrarySourceSection(
                id: "remote",
                kind: LibrarySourceKind.remote,
                sources: [
                  LibrarySource(
                    id: "plex-1",
                    label: "Plex",
                    library: library,
                    type: RemoteSourceType.plex,
                  ),
                ],
              ),
            ],
            colors: const PlEditConfig(),
            localizations: l,
            onPlay: played.add,
            onEnqueue: enqueued.add,
            onAddMedia: () {},
            onContextMenu: (_) {},
            onNewPlaylist: () {},
            onSavePlaylist: () {},
            onImportPlaylists: () {},
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey("section:$playlistsSectionId")));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets("a narrow library has the playlists and their tracks as tabs", (
    tester,
  ) async {
    await pump(tester, width: 400);
    // The playlist picked and the tracks of it are the two tabs, as the
    // artists and the tracks are of the music.
    final browse = find.byKey(const ValueKey("library-page-browse"));
    final tracks = find.byKey(const ValueKey("library-page-tracks"));
    expect(browse, findsOneWidget);
    expect(tracks, findsOneWidget);
    // The first tab says what the page lists, the second the playlist
    // picked and how many tracks it has, in a badge.
    expect(
      find.descendant(of: browse, matching: find.text(l10n.mlSectionPlaylists)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tracks, matching: find.text("Road trip")),
      findsOneWidget,
    );
    expect(
      find.descendant(of: tracks, matching: find.text("2")),
      findsOneWidget,
    );
    // The playlists are no line of chips above them.
    expect(
      find.byKey(const ValueKey("options:$playlistsSectionId")),
      findsNothing,
    );
  });

  testWidgets("a wide library lists the playlists beside the tracks", (
    tester,
  ) async {
    await pump(tester, width: 800);
    final first = tester.getTopLeft(find.text("Road trip"));
    final other = tester.getTopLeft(find.text("Other"));
    expect(other.dx, first.dx);
    expect(other.dy, greaterThan(first.dy));
    expect(
      tester.getTopLeft(find.text("Local two")).dx,
      greaterThan(first.dx + 150),
    );
    // What the section does is buttons under the list, with their names.
    expect(
      find.byKey(ValueKey("action:${l10n.mlNewPlaylistRow}")),
      findsOneWidget,
    );
    expect(
      find.byKey(ValueKey("action:${l10n.mlImportPlaylistRow}")),
      findsOneWidget,
    );
  });

  testWidgets(
    "the playlists page has its actions at the bottom, the tracks page Enqueue and Play",
    (tester) async {
      await pump(tester, width: 400);
      await tester.tap(find.byKey(const ValueKey("library-page-browse")));
      await tester.pumpAndSettle();
      final newPlaylist = tester.getRect(
        find.byKey(ValueKey("action:${l10n.mlNewPlaylistRow}")),
      );
      final list = tester.getRect(find.text("Other"));
      expect(newPlaylist.top, greaterThan(list.bottom));
      await tester.tap(find.byKey(const ValueKey("library-page-tracks")));
      await tester.pumpAndSettle();
      final status = tester.getRect(find.text(l.mlTrackCount(2)));
      final play = tester.getRect(find.byKey(const ValueKey("playlists-play")));
      final enqueue = tester.getRect(
        find.byKey(const ValueKey("playlists-enqueue")),
      );
      // The count has a line above the buttons, which share one.
      expect(play.top, greaterThan(status.bottom - 1));
      expect(play.top, enqueue.top);
      expect(play.left, greaterThan(enqueue.right - 1));
      await tester.tap(find.byKey(const ValueKey("playlists-play")));
      await tester.tap(find.byKey(const ValueKey("playlists-enqueue")));
      expect(played.single, [remote, "/music/two.mp3"]);
      expect(enqueued.single, [remote, "/music/two.mp3"]);
    },
  );

  testWidgets("a track of a server has its logo over its picture", (
    tester,
  ) async {
    await pump(tester, width: 800);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SourceTypeLogo), findsOneWidget);
    expect(find.byKey(ValueKey("playlist-cover:$remote")), findsOneWidget);
    expect(
      find.byKey(const ValueKey("playlist-cover:/music/two.mp3")),
      findsOneWidget,
    );
  });
}
