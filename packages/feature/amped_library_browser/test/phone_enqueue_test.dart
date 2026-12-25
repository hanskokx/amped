import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));

  Future<List<List<String>>> pump(
    WidgetTester tester, {
    MusicLayout layout = MusicLayout.drill,
    bool guest = false,
    LibraryViewSettings? settings,
    Future<Uint8List?> Function(String)? coverLoader,
    List<LibraryViewSettings>? remembered,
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
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          LibraryBrowserLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LibraryView(
            touch: true,
            sourcesOnTop: true,
            settings: settings ?? LibraryViewSettings(musicLayout: layout),
            coverLoader: coverLoader,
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
            onSettingsChanged: remembered?.add,
          ),
        ),
      ),
    );
    await pickSource(tester, "Music");
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    return enqueued;
  }

  testWidgets("a long press on a track starts selecting several", (
    tester,
  ) async {
    final enqueued = await pump(tester);
    await tester.longPress(find.text("A1"));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text("A2"));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey("library-enqueue")));
    await tester.pump();
    expect(enqueued.single, ["a1", "a2"]);
  });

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
    // And counted as artists, not as the tracks, of which none are picked.
    expect(find.text(l10n.mlTouchSelectedCount(2)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey("library-enqueue")));
    await tester.pump();
    expect(enqueued.single, unorderedEquals(["a1", "a2", "a3", "b1"]));
  });

  testWidgets("the Details sheet pages through several selected tracks", (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text("Select"));
    await tester.pump();
    await tester.tap(find.text("A1"));
    await tester.tap(find.text("A2"));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey("library-details")));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l10n.mlDetailsPage(2, 2)), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l10n.mlDetailsPage(1, 2)), findsOneWidget);
  });

  testWidgets("a saved playlist on a phone has Add and Remove buttons", (
    tester,
  ) async {
    final saved = SavedPlaylists();
    addTearDown(saved.dispose);
    final made = (await tester.runAsync(
      () => saved.create("Mix", const [
        SavedPlaylistItem("/a.mp3", title: "Ann - First"),
        SavedPlaylistItem("/b.mp3", title: "Bob - Second"),
      ]),
    ))!;
    final added = <int>[];
    final addedPaths = <List<String>>[];
    final removed = <List<int>>[];
    final library = MediaLibrary();
    await library.fill(
      (add, _) async => add([
        const TrackTags("/c.mp3", artist: "Cy", album: "Three", title: "Third"),
        const TrackTags("/d.mp3", artist: "Di", album: "Four", title: "Fourth"),
      ]),
    );
    tester.view.physicalSize = const Size(1170, 2400);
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
            library: library,
            colors: const PlEditConfig(),
            localizations: l,
            onPlay: (_) {},
            onEnqueue: (_) {},
            onAddMedia: () {},
            onContextMenu: (_) {},
            playlists: saved,
            onAddToPlaylist: added.add,
            onAddPathsToPlaylist: (id, paths) => addedPaths.add(paths),
            onRemoveFromPlaylist: (id, indices) => removed.add(indices),
          ),
        ),
      ),
    );
    await tester.tap(find.text(l10n.mlSectionPlaylists).first);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    // Told apart: the title on a line, the artist under it.
    expect(find.text("First"), findsOneWidget);
    expect(find.text(l10n.mlEnqueueAll), findsNothing);
    // Add opens a picker of the library's tracks; nothing is added until the
    // button at its bottom is tapped.
    await tester.ensureVisible(find.byKey(const ValueKey("playlist-add")));
    await tester.tap(find.byKey(const ValueKey("playlist-add")));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l10n.mlPlaylistPickTitle("Mix")), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey("pick:/d.mp3")));
    await tester.tap(find.byKey(const ValueKey("pick:/c.mp3")));
    await tester.pump();
    expect(addedPaths, isEmpty);
    await tester.tap(find.text(l10n.mlPlaylistPickAdd(2)));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(addedPaths.single, ["/d.mp3", "/c.mp3"]);
    // The player's queue is the other way to add.
    await tester.ensureVisible(find.byKey(const ValueKey("playlist-add")));
    await tester.tap(find.byKey(const ValueKey("playlist-add")));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey("pick-queue")));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(added, [made.id]);
    await tester.tap(find.text("Second"));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey("playlist-remove")));
    await tester.tap(find.byKey(const ValueKey("playlist-remove")));
    expect(removed.single, [1]);

    // A long press starts selecting, and the bar has the way out.
    await tester.longPress(find.text("First"));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey("playlist-add")), findsNothing);
    await tester.tap(find.byKey(const ValueKey("library-select")));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const ValueKey("playlist-add")), findsOneWidget);
  });
  testWidgets("Save queue is dimmed while the player's playlist is empty", (
    tester,
  ) async {
    final saved = SavedPlaylists();
    addTearDown(saved.dispose);
    var savedCount = 0;
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Future<void> show({required bool can}) async {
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
              library: MediaLibrary(),
              colors: const PlEditConfig(),
              localizations: l,
              onPlay: (_) {},
              onEnqueue: (_) {},
              onAddMedia: () {},
              onContextMenu: (_) {},
              playlists: saved,
              onSavePlaylist: () => savedCount++,
              canSavePlaylist: can,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text(l10n.mlSectionPlaylists).first);
      await tester.pump(const Duration(seconds: 1));
    }

    final button = find.byKey(ValueKey("action:${l10n.mlSavePlaylistRow}"));
    await show(can: false);
    await tester.tap(button);
    expect(savedCount, 0);
    await show(can: true);
    await tester.tap(button);
    expect(savedCount, 1);
  });

  test("the artwork settings are kept and off by default", () async {
    expect(const LibraryViewSettings().albumArtwork, isFalse);
    expect(const LibraryViewSettings().bookArtwork, isFalse);
    expect(const LibraryViewSettings().podcastArtwork, isFalse);
    final store = MemoryKeyValueStore();
    await const LibraryViewSettings(
      albumArtwork: true,
      bookArtwork: true,
      podcastArtwork: true,
    ).save(store);
    final saved = LibraryViewSettings.load(store);
    expect(saved.albumArtwork, isTrue);
    expect(saved.bookArtwork, isTrue);
    expect(saved.podcastArtwork, isTrue);
  });

  testWidgets("the artwork options survive what the view remembers", (
    tester,
  ) async {
    final remembered = <LibraryViewSettings>[];
    await pump(
      tester,
      settings: const LibraryViewSettings(
        albumArtwork: true,
        bookArtwork: true,
      ),
      remembered: remembered,
    );
    await tester.drag(find.text("A1"), const Offset(400, 0));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text("One"));
    await tester.pump(const Duration(seconds: 1));
    expect(remembered, isNotEmpty);
    expect(remembered.last.albumArtwork, isTrue);
    expect(remembered.last.bookArtwork, isTrue);
  });

  for (final on in [false, true]) {
    testWidgets("album artwork before the rows is ${on ? "shown" : "off"}", (
      tester,
    ) async {
      await pump(
        tester,
        settings: LibraryViewSettings(
          musicLayout: MusicLayout.tracks,
          albumArtwork: on,
        ),
        coverLoader: (_) async => null,
      );
      expect(
        find.byKey(const ValueKey("row-cover:a1")),
        on ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets("All and None toggle every row of the page of albums", (
    tester,
  ) async {
    final enqueued = await pump(tester);
    await tester.tap(find.text("Select"));
    await tester.pump();
    // The page of albums, one swipe back from the tracks.
    await tester.drag(find.text("A1"), const Offset(400, 0));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text("One"));
    await tester.pump(const Duration(seconds: 1));
    // One of two albums is picked: the button says All, and picks the rest.
    expect(find.text(l10n.mlTouchAll), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey("library-select-all")));
    await tester.pump(const Duration(seconds: 1));
    await tester.ensureVisible(find.byKey(const ValueKey("library-enqueue")));
    await tester.tap(find.byKey(const ValueKey("library-enqueue")));
    await tester.pump();
    expect(enqueued.last, unorderedEquals(["a1", "a2", "a3", "b1"]));
    // All are picked now: the button reads None, and empties the picks.
    // The strip scrolls sideways; bring the button back into view, and let
    // the scroll land, so the tap hits it where it now is.
    final selectAll = find.byKey(const ValueKey("library-select-all"));
    await tester.ensureVisible(selectAll);
    await tester.pump();
    await tester.tap(selectAll);
    await tester.pump(const Duration(seconds: 1));
    // Nothing is picked now: the tracks (all of them) are what is enqueued.
    final before = enqueued.length;
    await tester.ensureVisible(find.byKey(const ValueKey("library-enqueue")));
    await tester.tap(find.byKey(const ValueKey("library-enqueue")));
    await tester.pump();
    expect(enqueued.length, before + 1);
    expect(enqueued.last, isNot(unorderedEquals(["a3"])));
  });

  testWidgets("All on the tracks selects them all, and None clears", (
    tester,
  ) async {
    final enqueued = await pump(tester);
    await tester.tap(find.text("Select"));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey("library-select-all")));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l10n.mlTouchSelectedCount(4)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey("library-select-all")));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l10n.mlTouchSelectedCount(4)), findsNothing);
    expect(enqueued, isEmpty);
  });
}

/// Picks the source named [name]: where a phone's button names the one picked,
/// from the list it opens.
Future<void> pickSource(WidgetTester tester, String name) async {
  final picker = find.byKey(const ValueKey("source-picker"));
  if (picker.evaluate().isEmpty) {
    await tester.tap(find.text(name).first);
    return;
  }
  await tester.tap(picker);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(
    find.descendant(of: find.byType(MenuItemButton), matching: find.text(name)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}
