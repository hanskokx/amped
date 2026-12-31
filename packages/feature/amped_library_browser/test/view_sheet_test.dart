import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_columns.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));
  late List<LibraryViewSettings> saved;

  Future<void> show(
    WidgetTester tester,
    List<TrackTags> tracks,
    LibrarySource Function(MediaLibrary library) source,
    LibrarySourceKind kind,
  ) async {
    saved = [];
    tester.view.physicalSize = const Size(420, 800) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final library = MediaLibrary.videos();
    await library.fill((add, _) async => add(tracks));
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
            sections: [
              LibrarySourceSection(
                id: "s",
                kind: kind,
                sources: [source(library)],
              ),
            ],
            colors: const PlEditConfig(),
            localizations: l,
            onSettingsChanged: saved.add,
            onShowChoices: (_) {},
            onPlay: (_) {},
            onEnqueue: (_) {},
            onAddMedia: () {},
            onContextMenu: (_) {},
          ),
        ),
      ),
    );
    await pickSource(tester, "Src");
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey("library-view")));
    await tester.pumpAndSettle();
  }

  // The video sheet is taller than the screen: scroll the row into view
  // before tapping it.
  Future<void> tapRow(WidgetTester tester, String key) async {
    final row = find.byKey(ValueKey(key));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  final songs = [
    for (final (i, n) in ["Cee", "Aye", "Bee"].indexed)
      TrackTags("/m/$i", artist: "Art", album: "Alb", title: n, year: 2000 + i),
  ];

  Finder sortRows() => find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith("view-sort:"),
  );

  testWidgets("the View sheet sorts the tracks and flips the direction", (
    tester,
  ) async {
    await show(
      tester,
      songs,
      (lib) => LibrarySource(id: "m", label: "Src", library: lib),
      LibrarySourceKind.local,
    );
    await openSheet(tester);
    expect(find.text(l10n.mlTouchViewSort), findsOneWidget);
    expect(sortRows(), findsWidgets);
    // Another sort: the sheet closes, and the choice is remembered.
    final before = saved.length;
    final other = tester
        .widgetList(sortRows())
        .map((w) => w.key! as ValueKey<String>)
        .toList();
    expect(other.length, greaterThan(1));
    for (final key in other) {
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      expect(find.text(l10n.mlTouchViewSort), findsNothing);
      await openSheet(tester);
    }
    // The sort now in use shows an arrow, and a tap on it flips it, with
    // the sheet staying up.
    final up = find.byIcon(Icons.arrow_upward);
    final down = find.byIcon(Icons.arrow_downward);
    final ascending = up.evaluate().isNotEmpty;
    expect(ascending ? up : down, findsOneWidget);
    await tester.tap(find.byKey(other.last));
    await tester.pumpAndSettle();
    expect(find.text(l10n.mlTouchViewSort), findsOneWidget);
    expect((ascending ? down : up), findsOneWidget);
    expect(saved.length, greaterThan(before));
  });

  final movies = [
    const TrackTags("/v/a", title: "Heat", year: 1995, progress: 0.4),
    const TrackTags("/v/b", title: "Alien", year: 1979, progress: 1),
    const TrackTags("/v/c", title: "Blade"),
  ];

  testWidgets("a movie's View sheet lists the filters and the video order as "
      "rows", (tester) async {
    await show(
      tester,
      movies,
      (lib) => LibrarySource(id: "m", label: "Src", library: lib, movies: true),
      LibrarySourceKind.videos,
    );
    await openSheet(tester);
    // The filters are rows of the sheet's own, not the library's video bar.
    expect(find.text(l10n.mlTouchViewSortVideos), findsOneWidget);
    expect(find.text(l10n.mlTouchViewFilters), findsOneWidget);
    expect(find.byKey(const ValueKey("video-sort")), findsNothing);
    expect(find.byKey(const ValueKey("video-filter")), findsNothing);
    for (final name in [
      l10n.mlVideoFilterAll,
      l10n.mlVideoFilterInProgress,
      l10n.mlVideoFilterUnwatched,
    ]) {
      expect(
        find.byKey(ValueKey("view-filter:$name")),
        findsOneWidget,
        reason: name,
      );
    }
    for (final name in [
      l10n.mlVideoSortName,
      l10n.mlVideoSortWatched,
      l10n.mlVideoSortAired,
      l10n.mlVideoSortAdded,
    ]) {
      expect(
        find.byKey(ValueKey("view-video-sort:$name")),
        findsOneWidget,
        reason: name,
      );
    }
    // Picking a filter closes the sheet, the list narrows, and the choice is
    // remembered.
    await tapRow(tester, "view-filter:${l10n.mlVideoFilterInProgress}");
    expect(saved.last.videoFilter, VideoFilter.watching);
    expect(find.text("Heat"), findsOneWidget);
    expect(find.text("Alien"), findsNothing);
    // Hiding what was watched is a switch of its own, and the sheet stays up.
    await openSheet(tester);
    final toggle = find.byKey(ValueKey("view-toggle:${l10n.mlHideWatched}"));
    expect(toggle, findsOneWidget);
    final before = saved.last.hideWatched;
    await tapRow(tester, "view-toggle:${l10n.mlHideWatched}");
    expect(saved.last.hideWatched, !before);
    // So are video thumbnails, and they are remembered as well.
    final thumbnails = find.byKey(
      ValueKey("view-toggle:${l10n.mlVideoThumbnails}"),
    );
    expect(thumbnails, findsOneWidget);
    final beforeThumbnails = saved.last.videoThumbnails;
    await tapRow(tester, "view-toggle:${l10n.mlVideoThumbnails}");
    expect(saved.last.videoThumbnails, !beforeThumbnails);
    // Picking a video order closes the sheet, and the choice is remembered.
    // The sheet is still up from the switch above: a switch does not close it.
    await tapRow(tester, "view-video-sort:${l10n.mlVideoSortWatched}");
    expect(saved.last.videoSort, VideoSort.watched);
  });

  final casts = [
    const TrackTags("/p/1", artist: "A", album: "Pod", title: "e1"),
    const TrackTags("/p/2", artist: "A", album: "Pod", title: "e2"),
  ];

  testWidgets("a podcast's View sheet has a switch for hiding listened", (
    tester,
  ) async {
    await show(
      tester,
      casts,
      (lib) =>
          LibrarySource(id: "p", label: "Src", library: lib, podcast: true),
      LibrarySourceKind.podcasts,
    );
    await openSheet(tester);
    final row = find.byKey(ValueKey("view-toggle:${l10n.mlHideListened}"));
    expect(row, findsOneWidget);
    final before = tester.widget<Switch>(find.byType(Switch)).value;
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, !before);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, before);
    expect(saved, isNotEmpty);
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
