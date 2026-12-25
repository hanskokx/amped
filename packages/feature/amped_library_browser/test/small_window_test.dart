import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));

  Future<void> pump(
    WidgetTester tester, {
    required Size window,
    MusicLayout layout = MusicLayout.split,
    bool artwork = false,
    List<List<String>>? menus,
  }) async {
    final library = MediaLibrary();
    await library.fill(
      (add, _) async => add([
        for (var i = 0; i < 8; i++)
          TrackTags(
            "t$i",
            artist: "Artist $i",
            album: "Album $i",
            title: "Song $i",
            artistImageUrl: i == 0 ? "https://example.test/a.png" : null,
          ),
      ]),
    );
    tester.view.physicalSize = window * 3;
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
            settings: LibraryViewSettings(
              musicLayout: layout,
              albumArtwork: artwork,
            ),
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
            onPlay: (_) {},
            onEnqueue: (_) {},
            onAddMedia: () {},
            onContextMenu: menus?.add ?? (_) {},
          ),
        ),
      ),
    );
    await pickSource(tester, "Music");
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  for (final window in [const Size(380, 420), const Size(430, 700)]) {
    testWidgets(
      "$window: artists and albums sit side by side over the tracks",
      (
        tester,
      ) async {
        await pump(tester, window: window);
        final artist = tester.getTopLeft(find.text("Artist 0").first);
        final album = tester.getTopLeft(find.text("Album 0").first);
        final track = tester.getTopLeft(find.text("Song 0").first);
        expect((artist.dy - album.dy).abs(), lessThan(2));
        expect(album.dx, greaterThan(artist.dx + 100));
        expect(track.dy, greaterThan(artist.dy + 60));
        // Several rows of each list show, and the tracks keep the rest.
        expect(find.text("Artist 1").hitTestable(), findsOneWidget);
        expect(find.text("Song 0").hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets("a row's button opens what a long press does", (tester) async {
    final menus = <List<String>>[];
    await pump(tester, window: const Size(430, 700), menus: menus);
    await tester.tap(find.byKey(const ValueKey("more:t0")));
    await tester.pump();
    expect(menus, [
      ["t0"],
    ]);
  });

  testWidgets("in a short window the status and the buttons share a line", (
    tester,
  ) async {
    await pump(tester, window: const Size(380, 400));
    final status = tester.getCenter(find.text(l.mlTrackCount(8)));
    final play = tester.getCenter(find.byKey(const ValueKey("library-play")));
    expect((status.dy - play.dy).abs(), lessThan(8));
    expect(tester.takeException(), isNull);
  });

  testWidgets("in a tall window the status has a line of its own", (
    tester,
  ) async {
    await pump(tester, window: const Size(430, 700));
    final status = tester.getCenter(find.text(l.mlTrackCount(8)));
    final play = tester.getCenter(find.byKey(const ValueKey("library-play")));
    expect(play.dy - status.dy, greaterThan(10));
  });

  for (final layout in [MusicLayout.split, MusicLayout.drill]) {
    for (final on in [false, true]) {
      testWidgets("${layout.name}: artwork before artists and albums is "
          "${on ? "shown" : "off"}", (tester) async {
        await pump(
          tester,
          window: const Size(430, 700),
          layout: layout,
          artwork: on,
        );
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
      });
    }
  }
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
