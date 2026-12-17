import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));

  final menus = <List<String>>[];

  const music = [
    TrackTags("/1", artist: "Ann", album: "One", title: "First"),
    TrackTags("/2", artist: "Ann", album: "One", title: "Second"),
    TrackTags("/3", artist: "Bob", album: "Two", title: "Third"),
  ];
  const books = [
    TrackTags(
      "/b1",
      artist: "Herbert",
      album: "Dune",
      series: "Dune",
      title: "Part one",
    ),
    TrackTags(
      "/b2",
      artist: "Adams",
      album: "Guide",
      series: "Guide",
      title: "Part two",
    ),
  ];

  Future<List<List<String>>> show(
    WidgetTester tester,
    List<TrackTags> tracks,
    LibrarySource Function(MediaLibrary library) source,
    LibrarySourceKind kind, {
    MusicLayout layout = MusicLayout.tracks,
    Size window = const Size(1100, 700),
  }) async {
    final played = <List<String>>[];
    menus.clear();
    final library = MediaLibrary();
    await library.fill((add, _) async => add(tracks));
    tester.view.physicalSize = window;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          LibraryBrowserLocalizations.delegate,
          RemoteSourcesLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LibraryView(
            settings: LibraryViewSettings(
              musicLayout: layout,
              bookLayout: layout,
              treeWidth: 120,
              browserWidth: 200,
            ),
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
            onPlay: played.add,
            onEnqueue: (_) {},
            onAddMedia: () {},
            onContextMenu: menus.add,
          ),
        ),
      ),
    );
    await tester.tap(find.text("Src"));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    return played;
  }

  Future<void> layoutButton(WidgetTester tester, String name) async {
    await tester.tap(find.byKey(ValueKey("layout-button:$name")));
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets("switching layout with one track picked carries it over", (
    tester,
  ) async {
    await show(
      tester,
      music,
      (lib) => LibrarySource(id: "m", label: "Src", library: lib),
      LibrarySourceKind.local,
    );
    await tester.tap(find.text("Third"));
    await tester.pump(const Duration(milliseconds: 500));
    await layoutButton(tester, "browser");
    await tester.pump(const Duration(seconds: 1));
    // Its artist and album are picked in the panels beside the tracks, so
    // the tracks of the other artist are gone.
    expect(find.text("Third"), findsWidgets);
    expect(find.text("First"), findsNothing);
    expect(find.text("Second"), findsNothing);
  });

  testWidgets("switching layout with one album picked carries it over", (
    tester,
  ) async {
    await show(
      tester,
      music,
      (lib) => LibrarySource(id: "m", label: "Src", library: lib),
      LibrarySourceKind.local,
      layout: MusicLayout.browser,
    );
    await tester.tap(find.text("Two").first);
    await tester.pump(const Duration(milliseconds: 500));
    await layoutButton(tester, "split");
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Third"), findsWidgets);
    expect(find.text("First"), findsNothing);
    await layoutButton(tester, "tracks");
    expect(find.text("Third"), findsWidgets);
    expect(find.text("First"), findsNothing);
  });

  testWidgets("a book picked in one layout stays picked in the next", (
    tester,
  ) async {
    await show(
      tester,
      books,
      (lib) =>
          LibrarySource(id: "b", label: "Src", library: lib, audiobooks: true),
      LibrarySourceKind.audiobooks,
    );
    await tester.tap(find.text("Part two"));
    await tester.pump(const Duration(milliseconds: 500));
    await layoutButton(tester, "browser");
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Part two"), findsWidgets);
    expect(find.text("Part one"), findsNothing);
    await layoutButton(tester, "split");
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Part one"), findsNothing);
  });

  testWidgets("a podcast keeps its pick when the layout changes", (
    tester,
  ) async {
    await show(
      tester,
      const [
        TrackTags("/p1", artist: "Cast", album: "A", title: "Ep one"),
        TrackTags("/p2", artist: "Cast", album: "B", title: "Ep two"),
      ],
      (lib) =>
          LibrarySource(id: "p", label: "Src", library: lib, podcast: true),
      LibrarySourceKind.podcasts,
    );
    await tester.tap(find.text("Ep two"));
    await tester.pump(const Duration(milliseconds: 500));
    await layoutButton(tester, "browser");
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Ep two"), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  Future<void> rightClick(WidgetTester tester, Finder row) async {
    await tester.tap(row, buttons: kSecondaryButton);
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets("the context menu of a panel row is for the tracks of it", (
    tester,
  ) async {
    await show(
      tester,
      music,
      (lib) => LibrarySource(id: "m", label: "Src", library: lib),
      LibrarySourceKind.local,
      layout: MusicLayout.split,
    );
    await rightClick(tester, find.text("Two").first);
    expect(menus.last, ["/3"]);
    await rightClick(tester, find.text("Bob").first);
    expect(menus.last, ["/3"]);
    // A row with others picked before it: the tracks of that one only.
    await rightClick(tester, find.text("All (2 artists)").first);
    expect(menus.last, ["/1", "/2", "/3"]);
  });

  testWidgets("a book's panels open the menu for its author and series", (
    tester,
  ) async {
    await show(
      tester,
      books,
      (lib) =>
          LibrarySource(id: "b", label: "Src", library: lib, audiobooks: true),
      LibrarySourceKind.audiobooks,
      layout: MusicLayout.split,
    );
    await rightClick(tester, find.text("Adams").first);
    expect(menus.last, ["/b2"]);
    await rightClick(tester, find.text("Guide").first);
    expect(menus.last, ["/b2"]);
  });

  testWidgets("a narrow split library stacks its panels one above the other", (
    tester,
  ) async {
    await show(
      tester,
      music,
      (lib) => LibrarySource(id: "m", label: "Src", library: lib),
      LibrarySourceKind.local,
      layout: MusicLayout.split,
      window: const Size(420, 900),
    );
    expect(tester.takeException(), isNull);
    final artists = tester.getTopLeft(find.text("Ann").first);
    final albums = tester.getTopLeft(find.text("One").first);
    // Stacked: the albums are lower than the artists, not beside them.
    expect(albums.dy, greaterThan(artists.dy));
    await tester.tap(find.text("Two").first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text("Third"), findsWidgets);
    expect(find.text("First"), findsNothing);
  });
}
