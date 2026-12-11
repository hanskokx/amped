import "dart:async";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_layouts.dart";
import "package:amped_library_browser/src/screens/library_view_panels.dart";
import "package:amped_library_browser/src/screens/library_view_picks.dart";
import "package:amped_library_browser/src/screens/library_view_playlist_body.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

/// The window as the playlist and statistics bodies see it, with only what
/// they use: everything else throws, so a body that starts asking for more
/// fails here.
class _Host implements LayoutHost {
  _Host(this.view, {this.rows = const []}) {
    picks = Picks(changed: (change) => change(), remember: () => remembered++);
    panels = Panels(changed: (change) => change());
  }

  @override
  final LibraryView view;
  final List<PlayRow> rows;

  @override
  late final Picks picks;
  @override
  late final Panels panels;
  int remembered = 0;

  @override
  List<String> navPaths = const [];

  @override
  final ScrollController playlistScroll = ScrollController();

  /// Draws the body again, as the window does after a change.
  late void Function() redraw;

  @override
  void update(VoidCallback change) {
    change();
    redraw();
  }

  @override
  List<PlayRow> statRows(PlayList list) => rows;

  @override
  void trackMenu(
    String path,
    List<String> paths, [
    void Function(List<String> picked)? show,
  ]) {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError("The body asked the host for $invocation");
}

void main() {
  final localizations = lookupAppLocalizations(const Locale("en"));
  late ClassicSkinData skin;
  late List<List<String>> played;
  late List<List<String>> enqueued;

  setUpAll(() async {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      Uint8List(280 * 186 * 4),
      280,
      186,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    skin = ClassicSkinData(
      name: "test",
      images: {"pledit.bmp": await completer.future},
    );
  });

  setUp(() {
    played = [];
    enqueued = [];
  });

  LibraryView viewOf() => LibraryView(
    library: MediaLibrary(),
    settings: const LibraryViewSettings(),
    skin: skin,
    colors: skin.pledit,
    localizations: localizations,
    onPlay: played.add,
    onEnqueue: enqueued.add,
    onAddMedia: () {},
    onContextMenu: (_) {},
  );

  /// Shows [body] in a window of the usual size, drawn again whenever the
  /// host runs an update.
  Future<void> show(
    WidgetTester tester,
    _Host host,
    Widget Function() body,
  ) async {
    late StateSetter set;
    host.redraw = () => set(() {});
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(600, 400)),
          child: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (context) => Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 600,
                    height: 400,
                    child: StatefulBuilder(
                      builder: (context, setState) {
                        set = setState;
                        return body();
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  group("the statistics body", () {
    final rows = [
      PlayRow(
        label: "Artist - First",
        plays: 7,
        lastPlayed: DateTime(2026),
        location: "/m/first.mp3",
      ),
      PlayRow(
        label: "Artist - Second",
        plays: 2,
        lastPlayed: DateTime(2026),
        location: "/m/second.mp3",
      ),
    ];

    testWidgets("lists the rows, numbered, with their plays", (tester) async {
      final host = _Host(viewOf(), rows: rows);
      await show(
        tester,
        host,
        () => StatsBody(host: host, list: PlayList.mostPlayed),
      );

      expect(find.text("1. Artist - First"), findsOneWidget);
      expect(find.text("2. Artist - Second"), findsOneWidget);
      expect(find.text(localizations.mlStatsPlays(7)), findsOneWidget);
      expect(find.text(localizations.mlTrackCount(2)), findsOneWidget);
      expect(host.navPaths, ["/m/first.mp3", "/m/second.mp3"]);
    });

    testWidgets("says so when nothing was played", (tester) async {
      final host = _Host(viewOf());
      await show(
        tester,
        host,
        () => StatsBody(host: host, list: PlayList.mostPlayed),
      );

      expect(find.text(localizations.mlStatsNothingPlayed), findsOneWidget);
    });

    testWidgets("plays the row picked, else all of them", (tester) async {
      final host = _Host(viewOf(), rows: rows);
      await show(
        tester,
        host,
        () => StatsBody(host: host, list: PlayList.mostPlayed),
      );

      await tester.tap(find.textContaining(localizations.play));
      expect(played.single, ["/m/first.mp3", "/m/second.mp3"]);

      await tester.tap(find.text("2. Artist - Second"));
      await tester.pump();
      expect(host.picks.selected, {"/m/second.mp3"});

      await tester.tap(find.textContaining(localizations.play));
      expect(played.last, ["/m/second.mp3"]);
    });
  });

  group("the playlist body", () {
    const playlist = SavedPlaylist(1, "Road trip", [
      SavedPlaylistItem("/m/one.mp3", title: "One"),
      SavedPlaylistItem("/m/two.mp3", title: "Two"),
    ]);

    testWidgets("lists the tracks and counts them", (tester) async {
      final host = _Host(viewOf());
      await show(
        tester,
        host,
        () => PlaylistBody(host: host, playlist: playlist),
      );

      expect(find.text("One"), findsOneWidget);
      expect(find.text("Two"), findsOneWidget);
      expect(find.text(localizations.mlTrackCount(2)), findsOneWidget);
      expect(host.panels.names, ["tracks"]);
    });

    testWidgets("drops picks of tracks that are no longer listed", (
      tester,
    ) async {
      final host = _Host(viewOf());
      host.picks.selected = {"/m/one.mp3", "/m/gone.mp3"};
      await show(
        tester,
        host,
        () => PlaylistBody(host: host, playlist: playlist),
      );

      expect(host.picks.selected, {"/m/one.mp3"});
      expect(
        find.text(localizations.mlSelectedTrackCount(1)),
        findsOneWidget,
      );
    });
  });
}
