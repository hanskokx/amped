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
}
