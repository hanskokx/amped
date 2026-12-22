import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_columns.dart";
import "package:amped_library_browser/src/screens/library_view_podcast_body.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "fake_host.dart";

void main() {
  final localizations = lookupAppLocalizations(const Locale("en"));
  late ClassicSkinData skin;

  setUpAll(() async => skin = await testSkin());

  LibraryView viewOf({
    LibraryViewSettings settings = const LibraryViewSettings(),
  }) => LibraryView(
    library: MediaLibrary(),
    settings: settings,
    skin: skin,
    colors: skin.pledit,
    localizations: localizations,
    onPlay: (_) {},
    onEnqueue: (_) {},
    onAddMedia: () {},
    onContextMenu: (_) {},
  );

  Future<MediaLibrary> libraryOf(List<TrackTags> tracks) async {
    final library = MediaLibrary();
    await library.fill((add, _) async => add(tracks));
    return library;
  }

  group("what the podcast view shows", () {
    final episodes = [
      TrackTags(
        "/p/1",
        artist: "Show",
        album: "Show",
        title: "First",
        published: DateTime(2026),
      ),
      TrackTags(
        "/p/2",
        artist: "Show",
        album: "Show",
        title: "Second",
        published: DateTime(2026, 3),
        progress: 0.95,
      ),
      TrackTags(
        "/p/3",
        artist: "Show",
        album: "Show",
        title: "Third",
        published: DateTime(2026, 2),
        progress: 0.2,
      ),
    ];
    const source = LibrarySource(id: "pod", label: "Pod", podcast: true);
    late FakeHost host;
    late MediaLibrary library;

    setUp(() async {
      host = FakeHost(viewOf());
      library = await libraryOf(episodes);
    });

    PodcastRows rows() => PodcastRows.of(host, source, library);

    test("lists the newest episode first, until a heading is clicked", () {
      final shown = rows();

      expect(shown.books, isFalse);
      expect(shown.tracks.map((t) => t.title), ["Second", "Third", "First"]);
      expect(host.navPaths, ["/p/2", "/p/3", "/p/1"]);
    });

    test("sorts by the column and direction chosen", () {
      host.viewSettings
        ..sortColumn = LibraryColumn.title
        ..sortAscending = true;

      expect(rows().tracks.map((t) => t.title), ["First", "Second", "Third"]);
    });

    test("leaves out the episodes that count as listened to", () {
      host.viewSettings.hideListened = true;

      // The second is at 95 percent, past the 90 that counts as played.
      expect(rows().tracks.map((t) => t.title), ["Third", "First"]);
    });

    test("has only the tracks to move between for one podcast", () {
      rows();

      expect(host.panels.names, ["tracks"]);
    });

    test("drops the picks of what is no longer listed", () {
      host.picks.selected = {"/p/1", "/p/gone"};
      host.query.text = "First";

      final shown = rows();

      expect(host.picks.selected, {"/p/1"});
      expect(shown.target, ["/p/1"]);
    });

    test("acts on all the tracks when none are selected", () {
      expect(rows().target, rows().paths);
    });
  });

  group("what the audiobook view shows", () {
    const books = [
      TrackTags(
        "/b/2",
        artist: "Ann",
        album: "Beta",
        title: "Part 2",
        trackNumber: 2,
        series: "Saga",
      ),
      TrackTags(
        "/b/1",
        artist: "Ann",
        album: "Beta",
        title: "Part 1",
        trackNumber: 1,
        series: "Saga",
      ),
      TrackTags(
        "/b/3",
        artist: "Ann",
        album: "Alpha",
        title: "Only",
        trackNumber: 1,
      ),
      TrackTags(
        "/b/4",
        artist: "Bo",
        album: "Gamma",
        title: "Solo",
        trackNumber: 1,
      ),
    ];
    const source = LibrarySource(id: "ab", label: "Books", audiobooks: true);
    late FakeHost host;
    late MediaLibrary library;

    setUp(() async {
      host = FakeHost(viewOf());
      library = await libraryOf(books);
    });

    PodcastRows rows() => PodcastRows.of(host, source, library);

    test("groups the parts by book, in order, unless sorted otherwise", () {
      final shown = rows();

      expect(shown.books, isTrue);
      expect(shown.tracks.map((t) => t.title), [
        "Only",
        "Part 1",
        "Part 2",
        "Solo",
      ]);
    });

    test("sorts by the column chosen for the parts", () {
      host.viewSettings
        ..bookSortColumn = LibraryColumn.title
        ..bookSortAscending = false;

      expect(rows().tracks.first.title, "Solo");
    });

    test("narrows the books by the author picked", () {
      host.picks.artists = {"Bo"};

      final shown = rows();

      expect(shown.titles, ["Gamma"]);
      expect(shown.tracks.map((t) => t.title), ["Solo"]);
    });

    test("narrows the books by the series picked", () {
      host.picks.series = {"Saga"};

      final shown = rows();

      expect(shown.titles, ["Beta"]);
      expect(shown.tracks.map((t) => t.title), ["Part 1", "Part 2"]);
    });

    test("forgets a book picked that the authors picked do not have", () {
      host.picks.artists = {"Bo"};
      host.picks.albums = {"Alpha"};
      host.picks.selected = {"/b/3"};

      final shown = rows();

      expect(host.picks.albums, isEmpty);
      expect(host.picks.selected, isEmpty);
      expect(shown.tracks, hasLength(1));
    });

    test("lists several books unless exactly one is picked", () {
      expect(rows().severalBooks, isTrue);

      host.picks.albums = {"Beta"};
      expect(rows().severalBooks, isFalse);
    });

    test("has panels for authors, series and books in the split layout", () {
      final shown = rows();

      expect(shown.bookPanels, isNotNull);
      expect(host.panels.names, ["authors", "series", "books", "tracks"]);
      expect(
        host.panels.rows.keys,
        containsAll(["authors", "series", "books"]),
      );
    });

    test("swaps the panels whose look is covers for grids of them", () {
      host = FakeHost(
        viewOf(
          settings: const LibraryViewSettings(
            panelLooks: {
              PanelKeys.bookAuthors: PanelLook.covers,
              PanelKeys.books: PanelLook.covers,
            },
          ),
        ),
      );

      rows();

      // The panels in their order, the series one still a list.
      expect(host.grids, ["authors", "books"]);
    });

    test("keeps the panels plain lists when their looks are not covers", () {
      host = FakeHost(
        viewOf(
          settings: const LibraryViewSettings(
            panelLooks: {
              PanelKeys.bookAuthors: PanelLook.listCovers,
              PanelKeys.bookSeries: PanelLook.covers,
            },
          ),
        ),
      );

      rows();

      expect(host.grids, ["series"]);
    });

    test("has a book list and the tracks in the other layouts", () {
      host.viewSettings.bookLayout = MusicLayout.tracks;

      final shown = rows();

      expect(shown.bookPanels, isNull);
      expect(host.panels.names, ["list", "tracks"]);
    });

    test("moves the focus back to the tracks when its panel is gone", () {
      host.viewSettings.bookLayout = MusicLayout.tracks;
      host.panels.focus = "authors";

      rows();

      expect(host.panels.focus, "tracks");
    });
  });
}
