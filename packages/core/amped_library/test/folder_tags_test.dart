import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  String season(int n) => "Season $n";

  TrackTags tagged(
    TrackTags tags,
    FolderKind kind, {
    String folder = "/m",
  }) => folderTags(tags, folder: folder, kind: kind, seasonLabel: season);

  test("an untagged book takes its folder's name, and its parent's", () {
    final part = tagged(
      const TrackTags("/m/Ann Author/The Book/01 - Start.mp3"),
      FolderKind.audiobooks,
    );
    expect(part.album, "The Book");
    expect(part.artist, "Ann Author");
    expect(part.title, "01 - Start");
  });

  test("a book of one file at the top is named for the file", () {
    final book = tagged(
      const TrackTags("/m/Dune.mp3"),
      FolderKind.audiobooks,
    );
    expect(book.album, "Dune");
    expect(book.artist, isNull);
  });

  test("tags win over folder names", () {
    final part = tagged(
      const TrackTags("/m/x/y.mp3", album: "A", artist: "B", title: "C"),
      FolderKind.audiobooks,
    );
    expect((part.album, part.artist, part.title), ("A", "B", "C"));
  });

  test("an untagged podcast episode takes its folder as the show", () {
    expect(
      tagged(const TrackTags("/m/Show/e1.mp3"), FolderKind.podcasts).album,
      "Show",
    );
    expect(
      tagged(const TrackTags("/m/e1.mp3"), FolderKind.podcasts).album,
      "m",
    );
  });

  test("a movie has a title and no show or season", () {
    final movie = tagged(
      const TrackTags("/m/Heat (1995)/Heat.mkv", artist: "x", album: "y"),
      FolderKind.movies,
    );
    expect((movie.title, movie.artist, movie.album), ("Heat", null, null));
  });

  test("an episode gets its show, season and number from the path", () {
    final episode = tagged(
      const TrackTags("/m/The Show/Season 2/The Show S02E05 - Pilot.mkv"),
      FolderKind.shows,
    );
    expect(episode.artist, "The Show");
    expect(episode.album, "Season 2");
    expect(episode.discNumber, 2);
    expect(episode.trackNumber, 5);
    expect(episode.title, "Pilot");
  });

  test("an episode with no season folder takes the season of its name", () {
    final episode = tagged(
      const TrackTags("/m/The.Show.s03e01.mkv"),
      FolderKind.shows,
    );
    expect(episode.artist, "The Show");
    expect(episode.album, "Season 3");
    expect(episode.title, "The.Show.s03e01");
  });

  test("an unnumbered file is in the first season", () {
    final episode = tagged(
      const TrackTags("/m/The Show/Finale.mkv"),
      FolderKind.shows,
    );
    expect((episode.artist, episode.album), ("The Show", "Season 1"));
    expect(episode.trackNumber, isNull);
  });

  test("a watched folder that is one show names it", () {
    final episode = tagged(
      const TrackTags("/tv/Lost/Season 1/1x04 Walkabout.mkv"),
      FolderKind.shows,
      folder: "/tv/Lost",
    );
    expect((episode.artist, episode.album), ("Lost", "Season 1"));
    expect((episode.trackNumber, episode.title), (4, "Walkabout"));
  });

  test("music and mixed folders are left as tagged", () {
    const tags = TrackTags("/m/a.mp3");
    expect(tagged(tags, FolderKind.music), tags);
    expect(tagged(tags, FolderKind.mixed), tags);
  });

  group("episode naming schemes", () {
    (String?, int?, int?, String?) read(String path) {
      final t = tagged(TrackTags("/tv/$path"), FolderKind.shows, folder: "/tv");
      return (t.artist, t.discNumber, t.trackNumber, t.title);
    }

    // The path under the watched folder, then the season, number and title.
    const inSeasonTwo = {
      "S02E05 - Pilot.mkv": (2, 5, "Pilot"),
      "s2e5 - Pilot.mkv": (2, 5, "Pilot"),
      "S02.E05.Pilot.mkv": (2, 5, "Pilot"),
      "S02 E05 - Pilot.mkv": (2, 5, "Pilot"),
      "Show_S02E05_Pilot.mkv": (2, 5, "Pilot"),
      "Show - S02E05E06 - Pilot.mkv": (2, 5, "Pilot"),
      "Show - S02E05-E06 - Pilot.mkv": (2, 5, "Pilot"),
      "Show - S02E05-06 - Pilot.mkv": (2, 5, "Pilot"),
      "Show - 2x05 - Pilot.mkv": (2, 5, "Pilot"),
      "Show - 02x05 - Pilot.mkv": (2, 5, "Pilot"),
      "Show Season 2 Episode 5 - Pilot.mkv": (2, 5, "Pilot"),
      "Show.Season.2.Ep.5.Pilot.mkv": (2, 5, "Pilot"),
      "Episode 5 - Pilot.mkv": (2, 5, "Pilot"),
      "Ep05 - Pilot.mkv": (2, 5, "Pilot"),
      "E05 - Pilot.mkv": (2, 5, "Pilot"),
      "05 - Pilot.mkv": (2, 5, "Pilot"),
      "05. Pilot.mkv": (2, 5, "Pilot"),
      "205 - Pilot.mkv": (2, 5, "Pilot"),
      "show.205.mkv": (2, 5, "show.205"),
      "Show - 5of6.mkv": (2, 5, "Show - 5of6"),
      "Show.S02E05.Pilot.1080p.WEB-DL.x264-GRP.mkv": (2, 5, "Pilot"),
      "Show.S02E05.720p.HDTV.x264.mkv": (2, 5, "Show.S02E05.720p.HDTV.x264"),
      "Show - S02E05 - The Long Night [1080p].mkv": (2, 5, "The Long Night"),
    };
    for (final MapEntry(key: name, value: (season, number, title))
        in inSeasonTwo.entries) {
      test(name, () {
        expect(read("Show/Season 2/$name"), ("Show", season, number, title));
      });
    }

    test("an absolute number, as anime is named", () {
      expect(read("Show/[Group] Show - 012 [1080p].mkv"), (
        "Show",
        1,
        12,
        "[Group] Show - 012 [1080p]",
      ));
      expect(read("Show/Show - 1045v2.mkv").$3, 1045);
    });

    test("an episode named by its date", () {
      expect(read("Daily/Daily 2024-03-15 Guest.mkv"), (
        "Daily",
        2024,
        315,
        "Guest",
      ));
      expect(read("Daily/daily.2024.03.15.mkv").$3, 315);
    });

    test("season folders are named many ways", () {
      for (final folder in [
        "Season 02",
        "season2",
        "S02",
        "Series 2",
        "Staffel 2",
        "Season 2 (2019)",
        "Season 2 - The Return",
      ]) {
        expect(read("Show/$folder/05.mkv").$1, "Show", reason: folder);
        expect(read("Show/$folder/05.mkv").$2, 2, reason: folder);
      }
      expect(read("Show/Specials/05.mkv").$2, 0);
    });

    test("a folder can name the show and its season together", () {
      for (final folder in ["Lost Season 2", "Lost.S02.1080p.BluRay"]) {
        expect(read("$folder/05 - Pilot.mkv"), ("Lost", 2, 5, "Pilot"));
      }
    });

    test("numbers that are no episode number are left alone", () {
      for (final name in ["24 Hours", "1917", "Show 1920x1080", "Se7en"]) {
        expect(read("Show/$name.mkv").$3, isNull, reason: name);
        expect(read("Show/$name.mkv").$2, 1, reason: name);
      }
    });
  });
}
