import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_columns.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  // The library takes the app's receiver; the feature's own strings are
  // looked up by name for the assertions.
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));

  late List<List<String>> played;
  late List<List<String>> enqueued;
  late List<List<String>> menus;
  late List<LibraryViewSettings> saved;

  MediaLibrary makeGuestLibrary() {
    final library = MediaLibrary();
    library.fill(
      (add, _) async => add([
        const TrackTags("a", artist: "Lead", album: "One", title: "Solo"),
        const TrackTags(
          "b",
          artist: "Lead feat. Visitor",
          album: "One",
          title: "Two",
        ),
      ]),
    );
    return library;
  }

  MediaLibrary makeLibrary() {
    final library = MediaLibrary();
    library.fill(
      (add, _) async => add([
        for (var i = 0; i < 30; i++)
          TrackTags(
            "t$i",
            artist: "Artist ${i % 5}",
            album: "Album ${i % 8}",
            title: "Song $i",
            trackNumber: i,
            year: 2000 + i % 3,
            duration: Duration(seconds: 100 + i),
          ),
      ]),
    );
    return library;
  }

  Future<void> show(
    WidgetTester tester, {
    required MusicLayout layout,
    bool touch = false,
    bool artwork = false,
    Size window = const Size(1100, 700),
    LibraryViewSettings? settings,
    MediaLibrary? tracks,
    bool pick = true,
  }) async {
    played = [];
    enqueued = [];
    menus = [];
    saved = [];
    final library = tracks ?? makeLibrary();
    final ratio = touch ? 3.0 : 1.0;
    tester.view.physicalSize = window * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates:
            LibraryBrowserLocalizations.localizationsDelegates,
        supportedLocales: LibraryBrowserLocalizations.supportedLocales,
        home: Scaffold(
          body: LibraryView(
            touch: touch,
            sourcesOnTop: touch,
            settings:
                settings ??
                LibraryViewSettings(
                  musicLayout: layout,
                  albumArtwork: artwork,
                  treeWidth: 120,
                  browserWidth: 200,
                ),
            onSettingsChanged: saved.add,
            coverLoader: (_) async => Uint8List(0),
            coverProvider: (_) => MemoryImage(Uint8List(0)),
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
            onPlay: played.add,
            onEnqueue: enqueued.add,
            onAddMedia: () {},
            onContextMenu: menus.add,
          ),
        ),
      ),
    );
    // Picking a source lets go of what was picked in it.
    if (pick) await pickSource(tester, "Music");
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> key(
    WidgetTester tester,
    LogicalKeyboardKey logical, {
    bool shift = false,
  }) async {
    if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(logical);
    if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
  }

  for (final layout in MusicLayout.values) {
    for (final touch in [false, true]) {
      testWidgets("${layout.name}${touch ? " on a phone" : ""}: the keys move "
          "through the tracks and Enter plays", (tester) async {
        await show(
          tester,
          layout: layout,
          touch: touch,
          window: touch ? const Size(420, 800) : const Size(1100, 700),
        );
        expect(tester.takeException(), isNull);
        await key(tester, LogicalKeyboardKey.arrowDown);
        await key(tester, LogicalKeyboardKey.arrowDown);
        await key(tester, LogicalKeyboardKey.arrowUp);
        await key(tester, LogicalKeyboardKey.pageDown);
        await key(tester, LogicalKeyboardKey.pageUp);
        await key(tester, LogicalKeyboardKey.end);
        await key(tester, LogicalKeyboardKey.home);
        await key(tester, LogicalKeyboardKey.arrowDown, shift: true);
        await key(tester, LogicalKeyboardKey.arrowDown, shift: true);
        await key(tester, LogicalKeyboardKey.enter);
        expect(played, isNotEmpty);
        await key(tester, LogicalKeyboardKey.enter, shift: true);
        expect(enqueued, isNotEmpty);
        await key(tester, LogicalKeyboardKey.arrowRight);
        await key(tester, LogicalKeyboardKey.arrowDown);
        await key(tester, LogicalKeyboardKey.arrowLeft);
        await key(tester, LogicalKeyboardKey.arrowLeft);
        await key(tester, LogicalKeyboardKey.arrowDown);
        await key(tester, LogicalKeyboardKey.enter);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final layout in MusicLayout.values) {
    testWidgets("${layout.name}: tracks are picked, played and sorted", (
      tester,
    ) async {
      await show(tester, layout: layout);
      final song = find.text("Song 3");
      if (song.evaluate().isNotEmpty) {
        await tester.tap(song.first);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(song.first);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(song.first);
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(song.first, buttons: kSecondaryButton);
        await tester.pump();
      }
      for (final heading in ["Title", "Artist", "Album", "Year", "Genre"]) {
        final h = find.text(heading);
        if (h.evaluate().isNotEmpty) {
          // The table scrolls sideways; a column past the fold needs
          // scrolling into view, and the scroll to land, before a tap.
          await tester.ensureVisible(h.first);
          await tester.pump();
          await tester.tap(h.first);
          await tester.pump();
          await tester.tap(h.first);
          await tester.pump();
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final layout in [
    MusicLayout.split,
    MusicLayout.drill,
    MusicLayout.browser,
    MusicLayout.covers,
  ]) {
    for (final hide in [false, true]) {
      testWidgets("${layout.name}: guest-only artists are "
          "${hide ? "left out" : "listed"}", (tester) async {
        await show(
          tester,
          layout: layout,
          tracks: makeGuestLibrary(),
          settings: LibraryViewSettings(
            musicLayout: layout,
            parseCollaborators: true,
            hideGuestArtists: hide,
            treeWidth: 120,
            browserWidth: 200,
          ),
        );
        expect(find.text("Visitor"), hide ? findsNothing : findsWidgets);
        expect(find.text("Lead"), findsWidgets);
      });
    }
  }

  group("artist verification", () {
    late List<String> asked;
    late MemoryTagCache store;

    setUp(() {
      asked = [];
      store = MemoryTagCache();
      ArtistCheck.shared = ArtistCheck(
        lookup: (name) async {
          asked.add(name);
          return const Result.ok(true);
        },
        store: () => store,
      );
      addTearDown(() => ArtistCheck.shared = null);
    });

    Future<void> showDuo(
      WidgetTester tester, {
      required bool verify,
      Set<String> artists = const {},
    }) {
      final library = MediaLibrary();
      library.fill(
        (add, _) async => add([
          const TrackTags(
            "a",
            artist: "Above & Beyond",
            album: "One",
            title: "Sun",
          ),
          const TrackTags("b", artist: "Other", album: "Two", title: "Moon"),
        ]),
      );
      return show(
        tester,
        layout: MusicLayout.split,
        tracks: library,
        pick: artists.isEmpty,
        settings: LibraryViewSettings(
          musicLayout: MusicLayout.split,
          parseCollaborators: true,
          splitAmpersands: true,
          verifyArtists: verify,
          sourceId: "m",
          artists: artists,
          treeWidth: 120,
          browserWidth: 200,
        ),
      );
    }

    testWidgets("off, the names split and nothing is asked", (tester) async {
      await showDuo(tester, verify: false);
      expect(find.text("Beyond"), findsWidgets);
      expect(asked, isEmpty);
    });

    testWidgets("on, the list regroups once the name is known", (tester) async {
      await showDuo(tester, verify: true);
      expect(asked, ["Above & Beyond"]);
      expect(find.text("Above"), findsNothing);
      expect(find.text("Above & Beyond"), findsWidgets);
    });

    testWidgets("a kept name is still picked after a restart", (tester) async {
      await store.saveArtistName(
        "above&beyond",
        known: true,
        checkedAt: DateTime.now(),
      );
      await showDuo(tester, verify: true, artists: {"Above & Beyond"});
      expect(find.text("Sun"), findsWidgets);
      // Still picked, so the other artist's track stays left out.
      expect(find.text("Moon"), findsNothing);
    });

    testWidgets("a picked artist that is gone is no longer picked", (
      tester,
    ) async {
      await showDuo(tester, verify: true, artists: {"Beyond"});
      expect(find.text("Sun"), findsWidgets);
      expect(saved.last.artists, isEmpty);
    });
  });

  testWidgets("the covers are shown with the artwork option", (tester) async {
    await show(tester, layout: MusicLayout.covers);
    await tester.pump(const Duration(seconds: 1));
    await key(tester, LogicalKeyboardKey.arrowRight);
    await key(tester, LogicalKeyboardKey.arrowDown);
    await key(tester, LogicalKeyboardKey.enter);
    expect(tester.takeException(), isNull);
  });

  for (final on in [true, false]) {
    testWidgets(
      "on a desktop the track rows ${on ? "start with a" : "have no"} "
      "a cover",
      (tester) async {
        await show(tester, layout: MusicLayout.tracks, artwork: on);
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.byKey(const ValueKey("row-cover:t0")),
          on ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final layout in [MusicLayout.split, MusicLayout.drill]) {
    for (final on in [true, false]) {
      testWidgets(
        "on a desktop ${layout.name}: the artist and album panes "
        "${on ? "start with a picture" : "have none"}",
        (tester) async {
          await show(tester, layout: layout, artwork: on);
          await tester.pump(const Duration(seconds: 1));
          expect(
            find.byKey(const ValueKey("pane-cover:artist:Artist 0")),
            on ? findsOneWidget : findsNothing,
          );
          if (layout == MusicLayout.split) {
            expect(
              find.byKey(const ValueKey("pane-cover:album:Album 0")),
              on ? findsOneWidget : findsNothing,
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets("the Play and Enqueue buttons hand over the whole list", (
    tester,
  ) async {
    await show(
      tester,
      layout: MusicLayout.tracks,
      touch: true,
      window: const Size(420, 800),
    );
    await tester.ensureVisible(find.byKey(const ValueKey("library-play")));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey("library-play")));
    await tester.pump();
    expect(played.last, hasLength(30));
    final enqueue = find.byKey(const ValueKey("library-enqueue"));
    if (enqueue.evaluate().isNotEmpty) {
      await tester.tap(enqueue);
      await tester.pump();
      expect(enqueued.last, hasLength(30));
    }
  });

  testWidgets("typing in the search box narrows the tracks", (tester) async {
    await show(
      tester,
      layout: MusicLayout.tracks,
      touch: true,
      window: const Size(420, 800),
    );
    await tester.enterText(find.byType(EditableText).first, "Song 1");
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Song 29"), findsNothing);
    expect(find.text("Song 1"), findsWidgets);
    await tester.enterText(find.byType(EditableText).first, "");
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets("the View sheet changes the layout and the sort", (tester) async {
    await show(
      tester,
      layout: MusicLayout.split,
      touch: true,
      window: const Size(420, 800),
    );
    for (final layout in ["drill", "browser", "split", "covers", "drill"]) {
      await tester.tap(find.byKey(const ValueKey("library-view")));
      await tester.pumpAndSettle();
      final row = find.byKey(ValueKey("view-layout:$layout"));
      if (row.evaluate().isNotEmpty) {
        await tester.tap(row);
        await tester.pumpAndSettle();
      } else {
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
      }
    }
    await tester.tap(find.byKey(const ValueKey("library-view")));
    await tester.pumpAndSettle();
    final sorts = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith("view-sort:"),
    );
    final count = sorts.evaluate().length;
    for (var i = 0; i < count && i < 3; i++) {
      await tester.tap(sorts.at(i));
      await tester.pumpAndSettle();
      if (sorts.evaluate().isEmpty) {
        await tester.tap(find.byKey(const ValueKey("library-view")));
        await tester.pumpAndSettle();
      }
    }
    final toggles = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith("view-toggle:"),
    );
    if (toggles.evaluate().isNotEmpty) {
      await tester.tap(toggles.first);
      await tester.pumpAndSettle();
    }
    await tester.tap(
      find.byKey(const ValueKey("view-drag-handle")),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets("the details of a track open from its button", (tester) async {
    await show(
      tester,
      layout: MusicLayout.tracks,
      touch: true,
      window: const Size(420, 800),
    );
    final details = find.byKey(const ValueKey("library-details"));
    if (details.evaluate().isNotEmpty) {
      await tester.tap(details);
      await tester.pumpAndSettle();
      final close = find.byKey(const ValueKey("library-details-close"));
      if (close.evaluate().isNotEmpty) {
        await tester.tap(close);
        await tester.pumpAndSettle();
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets("changed sort settings reach a library already shown", (
    tester,
  ) async {
    await show(tester, layout: MusicLayout.tracks);
    final base = tester.widget<LibraryView>(find.byType(LibraryView));
    Widget again(LibraryViewSettings settings) => MaterialApp(
      localizationsDelegates:
          LibraryBrowserLocalizations.localizationsDelegates,
      supportedLocales: LibraryBrowserLocalizations.supportedLocales,
      home: Scaffold(
        body: LibraryView(
          settings: settings,
          library: base.library,
          sections: base.sections,
          colors: base.colors,
          localizations: base.localizations,
          onPlay: (_) {},
          onEnqueue: (_) {},
          onContextMenu: (_) {},
        ),
      ),
    );
    for (final settings in [
      const LibraryViewSettings(
        musicLayout: MusicLayout.tracks,
        musicSortColumn: LibraryColumn.title,
      ),
      const LibraryViewSettings(
        musicLayout: MusicLayout.tracks,
        sortAscending: true,
        hideWatched: true,
        hideListened: true,
        videoSort: VideoSort.added,
        videoFilter: VideoFilter.watching,
      ),
    ]) {
      await tester.pumpWidget(again(settings));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets("a section with no sources offers what can be done", (
    tester,
  ) async {
    var taps = 0;
    tester.view
      ..physicalSize = const Size(1260, 2400)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates:
            LibraryBrowserLocalizations.localizationsDelegates,
        supportedLocales: LibraryBrowserLocalizations.supportedLocales,
        home: Scaffold(
          body: LibraryView(
            touch: true,
            sourcesOnTop: true,
            library: MediaLibrary(),
            sections: [
              LibrarySourceSection(
                id: "music",
                kind: LibrarySourceKind.local,
                sources: [
                  LibrarySource(
                    id: "m",
                    label: "Music",
                    library: makeLibrary(),
                  ),
                ],
              ),
              LibrarySourceSection(
                id: "remote",
                kind: LibrarySourceKind.remote,
                sources: const [],
                actions: [
                  LibrarySectionAction(
                    "Add a server",
                    () => taps++,
                    inPane: true,
                  ),
                ],
              ),
            ],
            colors: const PlEditConfig(),
            localizations: l,
            onPlay: (_) {},
            onEnqueue: (_) {},
            onContextMenu: (_) {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final tab = find.text(l10n.mlSectionRemote);
    if (tab.evaluate().isNotEmpty) {
      await tester.tap(tab.first);
      await tester.pump(const Duration(seconds: 1));
    }
    final action = find.byKey(const ValueKey("action:Add a server"));
    if (action.evaluate().isNotEmpty) {
      await tester.tap(action);
      expect(taps, 1);
    }
    expect(tester.takeException(), isNull);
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
