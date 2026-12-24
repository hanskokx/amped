import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/gestures.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

void main() {
  group("settings", () {
    test("hiding a panel's artwork keeps the look to come back to", () async {
      final settings = const LibraryViewSettings()
          .withPanelLook(PanelKeys.musicAlbums, PanelLook.covers)
          .withArtworkShown(PanelKeys.musicAlbums, false);
      expect(settings.lookOf(PanelKeys.musicAlbums), PanelLook.list);
      final store = MemoryKeyValueStore();
      await settings.save(store);
      final restored = LibraryViewSettings.load(
        store,
      ).withArtworkShown(PanelKeys.musicAlbums, true);
      expect(restored.lookOf(PanelKeys.musicAlbums), PanelLook.covers);
    });

    test("showing a plain list's artwork puts covers before its rows", () {
      final settings = const LibraryViewSettings().withArtworkShown(
        PanelKeys.musicArtists,
        true,
      );
      expect(settings.lookOf(PanelKeys.musicArtists), PanelLook.listCovers);
    });

    test("choosing a look shows the panel again", () {
      final settings = const LibraryViewSettings()
          .withArtworkShown(PanelKeys.books, false)
          .withPanelLook(PanelKeys.books, PanelLook.covers);
      expect(settings.lookOf(PanelKeys.books), PanelLook.covers);
    });

    test("the tracks' artwork leaves the panels as they were", () {
      final settings = const LibraryViewSettings(
        albumArtwork: true,
      ).withArtworkShown(PanelKeys.musicTracks, false);
      expect(settings.albumArtwork, isFalse);
      expect(settings.lookOf(PanelKeys.musicArtists), PanelLook.listCovers);
      expect(settings.lookOf(PanelKeys.musicAlbums), PanelLook.listCovers);
    });
  });

  group("menus", () {
    final l = lookupAppLocalizations(const Locale("en"));
    const tracks = [
      TrackTags("/m/1", artist: "Ann", album: "Alpha", title: "One"),
      TrackTags("/m/2", artist: "Bo", album: "Beta", title: "Two"),
    ];
    final menus = <(List<String>, PanelArtwork)>[];
    final choices = <List<NativeMenuItem>>[];
    final toggled = <(String, bool)>[];

    setUp(() {
      menus.clear();
      choices.clear();
      toggled.clear();
    });

    Future<void> show(
      WidgetTester tester,
      LibraryViewSettings settings,
    ) async {
      final library = MediaLibrary();
      await library.fill((add, _) async => add(tracks));
      await tester.pumpWidget(
        Localizations(
          locale: const Locale("en"),
          delegates: LibraryBrowserLocalizations.localizationsDelegates,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(size: Size(1000, 600)),
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 1000,
                  height: 600,
                  child: LibraryView(
                    library: library,
                    settings: settings,
                    colors: const PlEditConfig(),
                    localizations: l,
                    onPlay: (_) {},
                    onEnqueue: (_) {},
                    onAddMedia: () {},
                    onContextMenu: (_) {},
                    onPanelMenu: (paths, artwork) =>
                        menus.add((paths, artwork)),
                    onPanelArtwork: (panel, shown) =>
                        toggled.add((panel, shown)),
                    onShowChoices: choices.add,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> rightClick(WidgetTester tester, Offset at) async {
      await tester.tapAt(at, buttons: kSecondaryButton);
      await tester.pump(const Duration(milliseconds: 400));
    }

    Offset bottomOf(WidgetTester tester, String panel) =>
        tester.getRect(find.byKey(ValueKey("panel-space:$panel"))).bottomLeft +
        const Offset(20, -10);

    for (final layout in [MusicLayout.split, MusicLayout.covers]) {
      testWidgets("${layout.name}: a hidden panel offers its artwork back", (
        tester,
      ) async {
        await show(
          tester,
          LibraryViewSettings(musicLayout: layout)
              .withPanelLook(PanelKeys.musicAlbums, PanelLook.covers)
              .withArtworkShown(PanelKeys.musicAlbums, false),
        );
        expect(
          find.byKey(const ValueKey("cover:album:Ann\u0000Alpha")),
          findsNothing,
        );
        await rightClick(tester, bottomOf(tester, PanelKeys.musicAlbums));
        expect(choices.single.first.label, "Show artwork");
        choices.single.first.onSelected!();
        expect(toggled, [(PanelKeys.musicAlbums, true)]);
      });
    }

    testWidgets("a cover's menu names its panel", (tester) async {
      await show(
        tester,
        const LibraryViewSettings(musicLayout: MusicLayout.covers),
      );
      await tester.tap(
        find.text("Alpha").first,
        buttons: kSecondaryButton,
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(menus.single.$1, ["/m/1"]);
      expect(menus.single.$2, (panel: PanelKeys.musicAlbums, shown: true));
    });

    testWidgets("the tracks' empty space offers their artwork", (tester) async {
      await show(
        tester,
        const LibraryViewSettings(musicLayout: MusicLayout.covers),
      );
      await rightClick(tester, bottomOf(tester, PanelKeys.musicTracks));
      expect(choices.single.first.label, "Show artwork");
      choices.single.first.onSelected!();
      expect(toggled, [(PanelKeys.musicTracks, true)]);
    });
  });
}
