import "package:amped/src/library/library_sources.dart";
import "package:amped/src/mobile/mobile_library_groups.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const music = LibrarySource(id: "m", label: "Music");
  const podcast = LibrarySource(id: "p", label: "Shows", podcast: true);
  const books = LibrarySource(
    id: "b",
    label: "Books",
    podcast: true,
    audiobooks: true,
  );

  final tracks = [
    const TrackTags("1", artist: "beta", album: "Two", title: "Song"),
    const TrackTags("2", artist: "Alpha", album: "One", title: "Other song"),
    const TrackTags("3", title: "Loose"),
    const TrackTags("4", artist: "Alpha", album: "Three", title: "Third"),
  ];

  test("music is drilled into by artist, then album", () {
    final levels = libraryLevels(music);
    expect(levels, hasLength(2));
    expect(
      [for (final (name, _) in trackGroups(tracks, levels[0])) name],
      ["Alpha", "beta", null],
    );
    final alpha = pickedTracks(tracks, levels, ["Alpha"]);
    expect([for (final t in alpha) t.path], ["2", "4"]);
    expect(
      [
        for (final t in pickedTracks(tracks, levels, ["Alpha", "One"])) t.path,
      ],
      ["2"],
    );
  });

  test("tracks without an artist are still reached", () {
    final levels = libraryLevels(music);
    expect(pickedTracks(tracks, levels, [null]).single.path, "3");
  });

  test("podcasts and books are drilled into by their name alone", () {
    expect(libraryLevels(podcast), hasLength(1));
    expect(libraryLevels(books), hasLength(1));
  });

  test("episodes list the newest first, a book's parts in order", () {
    final parts = [
      TrackTags("old", trackNumber: 1, published: DateTime(2025)),
      TrackTags("new", trackNumber: 2, published: DateTime(2026)),
    ];
    expect(
      [for (final t in listedTracks(podcast, parts)) t.path],
      [
        "new",
        "old",
      ],
    );
    expect(
      [for (final t in listedTracks(books, parts)) t.path],
      [
        "old",
        "new",
      ],
    );
  });

  test("a search takes every word, wherever it is", () {
    expect(
      [for (final t in searchedTracks(tracks, "alpha SONG")) t.path],
      ["2"],
    );
    expect(searchedTracks(tracks, "song"), hasLength(2));
    expect(searchedTracks(tracks, "nothing"), isEmpty);
  });

  test("a track without a title is listed by its file's name", () {
    expect(
      trackName(const TrackTags("/music/Live/Folder AAC.m4a")),
      "Folder AAC",
    );
    expect(trackName(const TrackTags("/music/a.mp3", title: "A")), "A");
    expect(trackName(const TrackTags("amped-source://x/12")), isNull);
  });
}
