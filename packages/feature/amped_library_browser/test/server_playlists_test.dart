import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

const _tracks = [
  TrackTags("amped-source://p/2", artist: "Beta", title: "Second"),
  TrackTags("amped-source://p/1", artist: "Alpha", title: "First"),
];

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));

  late List<List<String>> played;
  late List<String> calls;
  late List<(String, String, List<String>)> added;
  final sourceMenus = <String>[];
  final sectionMenus = <LibrarySourceKind>[];

  Future<void> show(
    WidgetTester tester, {
    required bool touch,
    List<TrackTags>? tracks = _tracks,
    LibraryViewSettings settings = const LibraryViewSettings(),
    bool noCommandBar = false,
  }) async {
    played = [];
    calls = [];
    added = [];
    sourceMenus.clear();
    sectionMenus.clear();
    final saved = SavedPlaylists();
    addTearDown(saved.dispose);
    await saved.open(MemoryTagCache());
    await saved.create("Mine", const []);
    final ratio = touch ? 3.0 : 1.0;
    tester.view
      ..physicalSize =
          (touch ? const Size(420, 800) : const Size(1100, 700)) * ratio
      ..devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          LibraryBrowserLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: WasabiComponentOptions(
            noCommandBar: noCommandBar,
            child: LibraryView(
              settings: settings,
              touch: touch,
              sourcesOnTop: touch,
              playlists: saved,
              library: MediaLibrary(),
              sections: [
                LibrarySourceSection(
                  id: playlistsSectionId,
                  kind: LibrarySourceKind.playlists,
                  sources: [
                    LibrarySource(
                      id: "${serverPlaylistSourcePrefix}p:90",
                      label: "Road",
                      type: RemoteSourceType.plex,
                      serverPlaylist: ServerPlaylistView(
                        name: "Road",
                        tracks: tracks,
                      ),
                      onOpen: () => calls.add("open"),
                    ),
                    for (final (name, id, editable) in const [
                      ("Sea", "91", true),
                      ("Rules", "92", false),
                    ])
                      LibrarySource(
                        id: "${serverPlaylistSourcePrefix}p:$id",
                        label: name,
                        type: RemoteSourceType.plex,
                        serverPlaylist: ServerPlaylistView(
                          name: name,
                          sourceId: "p",
                          playlistId: id,
                          editable: editable,
                          tracks: const [],
                        ),
                      ),
                  ],
                ),
              ],
              colors: const PlEditConfig(),
              localizations: l,
              onPlay: played.add,
              onEnqueue: (p) => calls.add("enqueue ${p.length}"),
              onAddMedia: () {},
              onSourceMenu: (source) => sourceMenus.add(source.id),
              onSectionMenu: sectionMenus.add,
              onContextMenu: (p) => calls.add("menu ${p.length}"),
              onNewPlaylist: () {},
              onDropOnServerPlaylist: (source, playlist, paths) =>
                  added.add((source, playlist, paths)),
              onCopyPlaylist: (name, tracks) => calls.add(
                "copy $name ${[for (final t in tracks) t.title]}",
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (touch) {
      await tester.tap(
        find.byKey(const ValueKey("section:$playlistsSectionId")),
      );
      await tester.pumpAndSettle();
      // The tab opens on a playlist's tracks; its list is the page before.
      await tester.tap(find.byKey(const ValueKey("library-page-browse")));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text("Road"));
    await tester.pumpAndSettle();
  }

  testWidgets("its tracks have columns, whose headings sort them", (
    tester,
  ) async {
    await show(tester, touch: false);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(find.text("Artist"), findsOneWidget);
    expect(top("Second"), lessThan(top("First")));
    await tester.tap(find.text("Title"));
    await tester.pumpAndSettle();
    expect(top("First"), lessThan(top("Second")));
    await tester.tap(find.text("Title"));
    await tester.pumpAndSettle();
    expect(top("Second"), lessThan(top("First")));
    // A third press gives the playlist's own order back.
    await tester.tap(find.text("Artist"));
    await tester.tap(find.text("Artist"));
    await tester.tap(find.text("Artist"));
    await tester.pumpAndSettle();
    expect(top("Second"), lessThan(top("First")));
  });

  testWidgets("it keeps its buttons under a skin that hides the command bar", (
    tester,
  ) async {
    await show(tester, touch: false, noCommandBar: true);
    expect(find.text(l10n.mlPlayAll), findsOneWidget);
    expect(find.text(l10n.mlEnqueueAll), findsOneWidget);
    await tester.tap(find.text("Second"));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.mlPlaySelected));
    expect(played.single, ["amped-source://p/2"]);
  });

  testWidgets("its tracks are dropped on another playlist of the server, "
      "not on itself nor on one made by rules", (tester) async {
    await show(tester, touch: false);
    Future<void> dropOn(String name) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.text("Second")),
      );
      await gesture.moveBy(const Offset(0, 5));
      await gesture.moveTo(tester.getCenter(find.text(name).first));
      await tester.pump();
      await gesture.up();
      await tester.pump(const Duration(seconds: 1));
    }

    await dropOn("Road");
    await dropOn("Rules");
    expect(added, isEmpty);
    await dropOn("Sea");
    expect(added.single.$1, "p");
    expect(added.single.$2, "91");
    expect(added.single.$3, ["amped-source://p/2"]);
  });

  testWidgets("a right click on a server playlist opens no source menu, and "
      "one on a heading asks for its menu", (tester) async {
    await show(tester, touch: false);
    await tester.tap(find.text("Sea"), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(sourceMenus, isEmpty);
    await tester.tap(
      find.text(l10n.mlSectionPlaylists),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    expect(sectionMenus, [LibrarySourceKind.playlists]);
  });

  testWidgets("its pictures can be hidden", (tester) async {
    final pictures = find.byKey(
      const ValueKey("playlist-cover:amped-source://p/2"),
    );
    await show(tester, touch: false);
    expect(pictures, findsOneWidget);
    await show(
      tester,
      touch: false,
      settings: const LibraryViewSettings().withArtworkShown(
        PanelKeys.playlistTracks,
        false,
      ),
    );
    expect(pictures, findsNothing);
  });

  for (final touch in [false, true]) {
    final layout = touch ? "phone" : "desktop";

    testWidgets("$layout: a server playlist sits with the saved ones, and "
        "lists its tracks in the server's order", (tester) async {
      await show(tester, touch: touch);
      expect(find.textContaining("Second"), findsOneWidget);
      expect(
        tester.getTopLeft(find.textContaining("Second")).dy,
        lessThan(tester.getTopLeft(find.textContaining("First")).dy),
      );
    });

    testWidgets("$layout: it is played, enqueued and copied", (tester) async {
      await show(tester, touch: touch);
      Finder button(String key, String label) =>
          touch ? find.byKey(ValueKey(key)) : find.text(label);
      await tester.tap(button("playlists-play", l10n.mlPlayAll));
      await tester.tap(button("playlists-enqueue", l10n.mlEnqueueAll));
      await tester.tap(button("playlist-copy", l10n.mlSaveCopy));
      expect(played, [
        [for (final t in _tracks) t.path],
      ]);
      expect(calls, contains("enqueue 2"));
      expect(calls, contains("copy Road [Second, First]"));
    });
  }

  testWidgets("a playlist not read yet is asked for", (tester) async {
    await show(tester, touch: false, tracks: null);
    expect(calls, contains("open"));
  });
}
