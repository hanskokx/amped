import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_columns.dart";
import "package:amped_library_browser/src/screens/library_view_music_body.dart";
import "package:amped_library_browser/src/screens/library_view_tracks.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "fake_host.dart";

void main() {
  final localizations = lookupAppLocalizations(const Locale("en"));
  late ClassicSkinData skin;

  setUpAll(() async => skin = await testSkin());

  LibraryView viewOf() => LibraryView(
    library: MediaLibrary(),
    settings: const LibraryViewSettings(),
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

  const music = [
    TrackTags("/m/1", artist: "Ann", album: "One", title: "Cello", rating: 3),
    TrackTags("/m/2", artist: "Ann", album: "Two", title: "Alto", rating: 5),
    TrackTags("/m/3", artist: "Bo", album: "One", title: "Bass"),
  ];

  group("what the music view shows", () {
    late FakeHost host;
    late MediaLibrary library;

    setUp(() async {
      host = FakeHost(viewOf());
      library = await libraryOf(music);
    });

    MusicRows rows([LibrarySource? source]) =>
        MusicRows.of(host, source, library);

    test("lists everything when nothing is picked", () {
      final shown = rows();

      expect(shown.paths, hasLength(3));
      expect(host.navPaths, shown.paths);
      expect(shown.target, shown.paths);
      expect(shown.layout, MusicLayout.drill);
    });

    test("keeps to the artists and albums picked", () {
      host.picks.artists = {"Ann"};
      expect(
        rows().tracks.map((t) => t.title),
        unorderedEquals(["Cello", "Alto"]),
      );

      host.picks.albums = {"Two"};
      expect(rows().tracks.map((t) => t.title), ["Alto"]);
    });

    test("goes back to everything when an edit renamed what was picked", () {
      host.picks.artists = {"Gone"};
      host.picks.selected = {"/m/1"};

      final shown = rows();

      expect(host.picks.artists, isEmpty);
      expect(host.picks.selected, isEmpty);
      expect(shown.paths, hasLength(3));
    });

    test("forgets albums the picked artists do not have", () {
      host.picks.artists = {"Bo"};
      host.picks.albums = {"Two"};

      rows();

      expect(host.picks.albums, isEmpty);
    });

    test("a search hides tracks, and drops them from the selection", () {
      host.picks.selected = {"/m/1", "/m/3"};
      host.query.text = "Bass";

      final shown = rows();

      expect(shown.paths, ["/m/3"]);
      expect(host.picks.selected, {"/m/3"});
    });

    test("acts on the selected tracks, in the order listed", () {
      host.picks.selected = {"/m/3", "/m/1"};

      final shown = rows();

      expect(shown.target, ["/m/1", "/m/3"]);
    });

    test("sorts as the headings say", () {
      host.viewSettings
        ..musicSortColumn = LibraryColumn.title
        ..musicSortAscending = true;
      expect(rows().tracks.map((t) => t.title), ["Alto", "Bass", "Cello"]);

      host.viewSettings.musicSortAscending = false;
      expect(rows().tracks.map((t) => t.title), ["Cello", "Bass", "Alto"]);
    });

    test("sorts by the rating the window has, the best first", () {
      host.viewSettings
        ..musicSortColumn = LibraryColumn.rating
        ..musicSortAscending = false;

      expect(rows().tracks.map((t) => t.title), ["Alto", "Cello", "Bass"]);
    });

    test("says it is scanning, or asks for Escape again", () {
      expect(rows().scanStatus, isA<ScanningText>());

      host.cancelPrompt = Timer(const Duration(seconds: 3), () {});
      addTearDown(host.cancelPrompt!.cancel);
      expect(rows().scanStatus, isA<Text>());
    });
  });

  group("what the movie view shows", () {
    final movies = [
      const TrackTags(
        "/v/a",
        title: "Heat",
        genres: ["Crime"],
        progress: 1,
        added: null,
      ),
      TrackTags(
        "/v/b",
        title: "Alien",
        genres: const ["Horror"],
        added: DateTime(2026, 3),
      ),
      TrackTags(
        "/v/c",
        title: "Brazil",
        genres: const ["Horror", "Comedy"],
        added: DateTime(2026, 5),
      ),
    ];
    const source = LibrarySource(id: "movies", label: "Movies", movies: true);
    late FakeHost host;
    late MediaLibrary library;

    setUp(() async {
      host = FakeHost(viewOf());
      library = await libraryOf(movies);
    });

    test("uses the movie layout, a plain list by default", () {
      expect(MusicRows.of(host, source, library).layout, MusicLayout.tracks);
      expect(MusicRows.of(host, source, library).isMovies, isTrue);
    });

    test("keeps to the categories picked", () {
      host.picks.categories = {"Horror"};

      final shown = MusicRows.of(host, source, library);

      expect(
        shown.tracks.map((t) => t.title),
        unorderedEquals(["Alien", "Brazil"]),
      );
    });

    test("keeps to the playlists picked", () {
      const listed = LibrarySource(
        id: "movies",
        label: "Movies",
        movies: true,
        lists: {
          "Weekend": ["/v/b"],
        },
      );
      host.picks.lists = {"Weekend"};

      final shown = MusicRows.of(host, listed, library);

      expect(shown.paths, ["/v/b"]);
    });

    test("leaves out what was watched when asked", () {
      host.viewSettings.hideWatched = true;

      final shown = MusicRows.of(host, source, library);

      expect(shown.tracks.map((t) => t.title), isNot(contains("Heat")));
    });

    test("puts the most recently added first, the undated last", () {
      host.viewSettings.videoSort = VideoSort.added;

      final shown = MusicRows.of(host, source, library);

      expect(shown.tracks.map((t) => t.title), ["Brazil", "Alien", "Heat"]);
    });
  });

  group("what the show view shows", () {
    test("has no drill-down: shows have no albums to go through", () async {
      final host = FakeHost(viewOf());
      final library = await libraryOf(const [
        TrackTags("/v/e1", artist: "Severance", album: "Season 1"),
      ]);
      const source = LibrarySource(id: "shows", label: "Shows", shows: true);

      final shown = MusicRows.of(host, source, library);

      expect(shown.layout, MusicLayout.browser);
      expect(shown.video, isTrue);
    });
  });
}
