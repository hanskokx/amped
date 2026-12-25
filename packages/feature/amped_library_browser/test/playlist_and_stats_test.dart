import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupLibraryBrowserLocalizations(const Locale("en"));

  late List<List<String>> played;
  late List<String> calls;

  Future<void> showPlaylists(
    WidgetTester tester, {
    required bool touch,
  }) async {
    played = [];
    calls = [];
    final saved = SavedPlaylists();
    addTearDown(saved.dispose);
    await saved.open(MemoryTagCache());
    final road = await saved.create("Road trip", [
      for (var i = 0; i < 6; i++)
        SavedPlaylistItem("/m/$i.mp3", title: "Artist $i - Song $i"),
      const SavedPlaylistItem("/m/plain.mp3", title: "Plain"),
    ]);
    await saved.create("Other", const []);
    final ratio = touch ? 3.0 : 1.0;
    final window = touch ? const Size(420, 800) : const Size(1100, 700);
    tester.view
      ..physicalSize = window * ratio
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
          body: LibraryView(
            touch: touch,
            sourcesOnTop: touch,
            playlists: saved,
            library: MediaLibrary(),
            sections: [
              LibrarySourceSection(
                id: "remote",
                kind: LibrarySourceKind.remote,
                sources: [
                  LibrarySource(
                    id: "plex-1",
                    label: "Plex",
                    library: MediaLibrary(),
                    type: RemoteSourceType.plex,
                  ),
                ],
              ),
            ],
            colors: const PlEditConfig(),
            localizations: l,
            onPlay: played.add,
            onEnqueue: (p) => calls.add("enqueue ${p.length}"),
            onAddMedia: () {},
            onContextMenu: (_) => calls.add("menu"),
            onNewPlaylist: () => calls.add("new"),
            onSavePlaylist: () => calls.add("save"),
            onImportPlaylists: () => calls.add("import"),
            onRemoveFromPlaylist: (id, at) => calls.add("remove $at"),
            onMoveInPlaylist: (id, at, to) => calls.add("move $at $to"),
            onAddPathsToPlaylist: (id, paths) => calls.add("add $paths"),
            onAddToPlaylist: (id) async => calls.add("addqueue"),
            onPlaylistMenu: (id, [_]) => calls.add("playlist menu"),
            onPlaylistTrackMenu: (id, at, picked) =>
                calls.add("track menu $at"),
            onRenamePlaylist: (id, name) async => calls.add("rename $name"),
            onCreatePlaylist: (name) async => calls.add("create $name"),
          ),
        ),
      ),
    );
    final tab = find.byKey(const ValueKey("section:$playlistsSectionId"));
    await tester.tap(
      tab.evaluate().isNotEmpty
          ? tab
          : find.text(l10n.mlSectionPlaylists).first,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final road1 = find.text("Road trip");
    if (road1.evaluate().isNotEmpty) {
      await tester.tap(road1.first);
      await tester.pump(const Duration(seconds: 1));
    }
    expect(road.name, "Road trip");
  }

  for (final touch in [true]) {
    testWidgets("playlist tracks on ${touch ? "a phone" : "a desktop"}", (
      tester,
    ) async {
      await showPlaylists(tester, touch: touch);
      expect(tester.takeException(), isNull);
      final song = find.text("Song 2");
      expect(song, findsWidgets);
      await tester.tap(song.first);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(song.first, buttons: kSecondaryButton);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tapAt(const Offset(2, 2));
      await tester.pump();
      final other = find.text("Song 4");
      if (other.evaluate().isNotEmpty) {
        await tester.tap(other.first);
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Keys: move, extend, move within the playlist, then remove.
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowUp,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      // The buttons below the list.
      for (final label in [
        l.play,
        l10n.mlEnqueue,
        l10n.mlPlaylistAddShort,
        "Remove",
      ]) {
        final button = find.text(label);
        if (button.evaluate().isNotEmpty) {
          await tester.tap(button.last, warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 500));
          await tester.tapAt(const Offset(2, 2));
          await tester.pump(const Duration(milliseconds: 500));
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final touch in [false, true]) {
    testWidgets("the most and the last played on "
        "${touch ? "a phone" : "a desktop"}", (tester) async {
      final stats = PlayStats(() => null);
      addTearDown(stats.dispose);
      for (var i = 0; i < 4; i++) {
        for (var n = 0; n <= i; n++) {
          await stats.record(
            "/s/$i.mp3",
            PlayKind.music,
            title: "Song $i",
            artist: "Artist $i",
            album: "Album",
          );
        }
      }
      await stats.record("pod", PlayKind.podcast, title: "Cast");
      await stats.record("vid", PlayKind.video, title: "Film");
      final ratio = touch ? 3.0 : 1.0;
      tester.view
        ..physicalSize =
            (touch ? const Size(420, 800) : const Size(1000, 600)) * ratio
        ..devicePixelRatio = ratio;
      addTearDown(tester.view.reset);
      final selected = <List<String>>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            LibraryBrowserLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: LibraryView(
              touch: touch,
              sourcesOnTop: touch,
              playStats: stats,
              library: MediaLibrary(),
              coverLoader: (_) async => null,
              sections: [
                LibrarySourceSection(
                  id: "stats",
                  kind: LibrarySourceKind.statistics,
                  sources: [
                    for (final list in PlayList.values)
                      LibrarySource(
                        id: list.name,
                        label: "List ${list.name}",
                        playList: list,
                      ),
                  ],
                ),
              ],
              colors: const PlEditConfig(),
              localizations: l,
              onPlay: selected.add,
              onEnqueue: (_) {},
              onAddMedia: () {},
              onContextMenu: (_) {},
            ),
          ),
        ),
      );
      for (final list in PlayList.values) {
        final source = find.byKey(ValueKey("source:${list.name}"));
        if (source.evaluate().isEmpty) continue;
        await tester.ensureVisible(source.first);
        await tester.pump();
        await tester.tap(source.first);
        await tester.pump(const Duration(seconds: 1));
        final rows = find.textContaining("Song");
        if (rows.evaluate().isNotEmpty) {
          await tester.tap(rows.first);
          await tester.pump(const Duration(milliseconds: 100));
          await tester.tap(rows.first);
          await tester.pump(const Duration(milliseconds: 600));
        }
      }
      expect(tester.takeException(), isNull);
    });
  }
}
