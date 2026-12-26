import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

/// What a source holds, to see every layout over every kind of media.
enum _Media { music, books, podcasts, movies, shows }

List<TrackTags> _tracks(_Media media) => [
  for (var i = 0; i < 24; i++)
    TrackTags(
      "p$i",
      artist: switch (media) {
        _Media.shows => "Show ${i % 3}",
        _Media.books => "Author ${i % 3}",
        _ => "Artist ${i % 4}",
      },
      album: switch (media) {
        _Media.movies => null,
        _Media.shows => "Season ${i % 2 + 1}",
        _ => "Album ${i % 6}",
      },
      title: "Title $i",
      series: media == _Media.books ? "Series ${i % 2}" : null,
      trackNumber: i,
      discNumber: media == _Media.shows ? i % 2 + 1 : null,
      year: 1990 + i,
      duration: Duration(minutes: 20 + i),
      published: DateTime.utc(2020, 1 + i % 12, 1 + i),
      progress: i % 3 == 0 ? 1 : (i % 3 == 1 ? 0.4 : null),
      genres: const ["Drama"],
    ),
];

void main() {
  final l = lookupAppLocalizations(const Locale("en"));

  Future<List<List<String>>> show(
    WidgetTester tester,
    _Media media,
    MusicLayout layout, {
    required bool touch,
    Size? size,
  }) async {
    final played = <List<String>>[];
    final library = media == _Media.movies || media == _Media.shows
        ? MediaLibrary.videos()
        : MediaLibrary();
    await library.fill((add, _) async => add(_tracks(media)));
    final ratio = touch ? 3.0 : 1.0;
    final window =
        size ?? (touch ? const Size(420, 800) : const Size(1200, 800));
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
            settings: LibraryViewSettings(
              musicLayout: layout,
              bookLayout: layout,
              movieLayout: layout,
              podcastLayout: layout,
              albumArtwork: true,
              bookArtwork: true,
              treeWidth: 120,
              browserWidth: 200,
            ),
            coverLoader: (_) async => Uint8List(0),
            coverProvider: (_) => MemoryImage(Uint8List(0)),
            library: MediaLibrary(),
            sections: [
              LibrarySourceSection(
                id: "s",
                kind: switch (media) {
                  _Media.music => LibrarySourceKind.local,
                  _Media.books => LibrarySourceKind.audiobooks,
                  _Media.podcasts => LibrarySourceKind.podcasts,
                  _ => LibrarySourceKind.videos,
                },
                sources: [
                  LibrarySource(
                    id: "x",
                    label: "Src",
                    library: library,
                    podcast: media == _Media.podcasts,
                    audiobooks: media == _Media.books,
                    movies: media == _Media.movies,
                    shows: media == _Media.shows,
                  ),
                ],
              ),
            ],
            colors: const PlEditConfig(),
            localizations: l,
            onPlay: played.add,
            onEnqueue: (_) {},
            onAddMedia: () {},
            onContextMenu: (_) {},
          ),
        ),
      ),
    );
    await pickSource(tester, "Src");
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    return played;
  }

  for (final media in _Media.values) {
    for (final layout in MusicLayout.values) {
      for (final touch in [false, true]) {
        testWidgets("${media.name} as ${layout.name}"
            "${touch ? " on a phone" : ""}", (tester) async {
          final played = await show(tester, media, layout, touch: touch);
          expect(tester.takeException(), isNull);
          // Press what is listed: the first few labels, by tap, double tap
          // and secondary tap.
          final spots = [
            for (final e in find.byType(Text).hitTestable().evaluate().take(14))
              tester.getCenter(find.byWidget(e.widget).first),
          ];
          for (final (i, at) in spots.indexed) {
            await tester.tapAt(at);
            await tester.pump(const Duration(milliseconds: 60));
            if (i.isEven) {
              await tester.tapAt(at);
              await tester.pump(const Duration(milliseconds: 600));
            } else {
              await tester.tapAt(at, buttons: kSecondaryButton);
              await tester.pump(const Duration(milliseconds: 600));
              await tester.tapAt(const Offset(2, 2));
              await tester.pump();
            }
          }
          for (final k in [
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.arrowRight,
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.pageDown,
            LogicalKeyboardKey.end,
            LogicalKeyboardKey.arrowLeft,
            LogicalKeyboardKey.home,
            LogicalKeyboardKey.enter,
          ]) {
            await tester.sendKeyEvent(k);
            await tester.pump();
          }
          await tester.pump(const Duration(seconds: 1));
          expect(played, isNotEmpty);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  for (final media in _Media.values) {
    for (final layout in [
      MusicLayout.drill,
      MusicLayout.browser,
      MusicLayout.split,
      MusicLayout.covers,
    ]) {
      testWidgets("${media.name} as ${layout.name}: ctrl and shift pick "
          "several", (tester) async {
        await show(tester, media, layout, touch: false);
        final spots = [
          for (final e in find.byType(Text).hitTestable().evaluate().take(30))
            tester.getCenter(find.byWidget(e.widget).first),
        ];
        for (final (i, at) in spots.indexed) {
          final key = i % 3 == 0
              ? LogicalKeyboardKey.controlLeft
              : (i % 3 == 1
                    ? LogicalKeyboardKey.shiftLeft
                    : LogicalKeyboardKey.metaLeft);
          await tester.sendKeyDownEvent(key);
          await tester.tapAt(at);
          await tester.pump(const Duration(milliseconds: 80));
          await tester.sendKeyUpEvent(key);
        }
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final media in [_Media.music, _Media.books, _Media.podcasts]) {
    testWidgets("${media.name}: a pick is carried from layout to layout", (
      tester,
    ) async {
      await show(tester, media, MusicLayout.tracks, touch: false);
      for (final layout in [
        MusicLayout.covers,
        MusicLayout.split,
        MusicLayout.browser,
        MusicLayout.drill,
        MusicLayout.tracks,
        MusicLayout.split,
      ]) {
        final title = find.textContaining("Title ");
        if (title.evaluate().isNotEmpty) {
          await tester.tap(title.first, warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 600));
        }
        final button = find.byKey(ValueKey("layout-button:${layout.name}"));
        if (button.evaluate().isNotEmpty) {
          await tester.tap(button.first, warnIfMissed: false);
          await tester.pump(const Duration(seconds: 1));
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final media in _Media.values) {
    for (final size in const [Size(900, 600), Size(420, 380), Size(320, 560)]) {
      testWidgets("${media.name} on a touch screen of $size", (tester) async {
        for (final layout in [MusicLayout.split, MusicLayout.covers]) {
          await show(tester, media, layout, touch: true, size: size);
          final spots = [
            for (final e in find.byType(Text).hitTestable().evaluate().take(8))
              tester.getCenter(find.byWidget(e.widget).first),
          ];
          for (final at in spots) {
            await tester.tapAt(at);
            await tester.pump(const Duration(milliseconds: 80));
          }
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  for (final media in _Media.values) {
    testWidgets("${media.name}: the View sheet sorts, flips and filters, and "
        "the details of a pick can be dragged down", (tester) async {
      await show(tester, media, MusicLayout.tracks, touch: true);
      for (var round = 0; round < 3; round++) {
        final view = find.byKey(const ValueKey("library-view"));
        if (view.evaluate().isEmpty) break;
        await tester.tap(view);
        await tester.pumpAndSettle();
        final sorts = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith("view-sort:"),
        );
        final toggles = find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith("view-toggle:"),
        );
        if (sorts.evaluate().length > round) {
          await tester.tap(sorts.at(round));
        } else if (toggles.evaluate().isNotEmpty) {
          await tester.tap(toggles.first);
        }
        await tester.pumpAndSettle();
        final handle = find.byKey(const ValueKey("view-drag-handle"));
        if (handle.evaluate().isNotEmpty) {
          await tester.tap(handle);
          await tester.pumpAndSettle();
        }
      }
      final title = find.textContaining("Title ");
      if (title.evaluate().isNotEmpty) {
        await tester.tap(title.first);
        await tester.pump(const Duration(milliseconds: 600));
      }
      final details = find.byKey(const ValueKey("library-details"));
      if (details.evaluate().isNotEmpty) {
        await tester.tap(details);
        await tester.pumpAndSettle();
        final heading = find.byKey(const ValueKey("library-details-heading"));
        if (heading.evaluate().isNotEmpty) {
          await tester.drag(heading, const Offset(0, 120));
          await tester.pumpAndSettle();
        }
        final page = find.byKey(const ValueKey("library-details-pages"));
        if (page.evaluate().isNotEmpty) {
          await tester.drag(page, const Offset(-300, 0));
          await tester.pumpAndSettle();
        }
      }
      expect(tester.takeException(), isNull);
    });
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
