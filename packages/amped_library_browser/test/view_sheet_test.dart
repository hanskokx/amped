import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  late List<LibraryViewSettings> saved;

  final movies = [
    TrackTags(
      "/v/old",
      title: "Seen Long Ago",
      progress: 1,
      lastWatched: DateTime.utc(2020),
    ),
    TrackTags(
      "/v/new",
      title: "Seen Lately",
      progress: 0.4,
      lastWatched: DateTime.utc(2025),
    ),
    const TrackTags("/v/never", title: "Never Seen"),
  ];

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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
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
    await tester.tap(find.text("Src"));
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey("library-view")));
    await tester.pumpAndSettle();
  }

  double y(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text).first).dy;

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
    expect(find.text(l.mlTouchViewSort), findsOneWidget);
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
      expect(find.text(l.mlTouchViewSort), findsNothing);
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
    expect(find.text(l.mlTouchViewSort), findsOneWidget);
    expect((ascending ? down : up), findsOneWidget);
    expect(saved.length, greaterThan(before));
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
    final row = find.byKey(ValueKey("view-toggle:${l.mlHideListened}"));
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
