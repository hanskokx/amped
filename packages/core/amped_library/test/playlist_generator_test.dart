import "dart:math";

import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const a1 = TrackTags("a1", artist: "A", album: "X", genres: ["Rock"]);
  const a2 = TrackTags("a2", artist: "a ", album: "Y", genres: ["Pop"]);
  const b1 = TrackTags("b1", artist: "B", album: "X", genres: ["Jazz"]);
  const c1 = TrackTags("c1", artist: "C", album: "Z", genres: ["rock"]);
  const d1 = TrackTags("d1", artist: "D", album: "W", genres: ["Jazz"]);
  const none = TrackTags("n");
  const library = [a1, a2, b1, c1, d1, none];

  List<String> run(
    PlaylistCriterion criterion, {
    List<TrackTags> seeds = const [a1],
    int limit = 50,
  }) => PlaylistGenerator.generate(
    library: library,
    seeds: seeds,
    criterion: criterion,
    limit: limit,
    random: Random(1),
  );

  test("same artist ignores case and spacing, seeds come first", () {
    expect(run(PlaylistCriterion.artist), ["a1", "a2"]);
  });

  test("same album and same genre", () {
    expect(run(PlaylistCriterion.album), ["a1", "b1"]);
    expect(run(PlaylistCriterion.genre), ["a1", "c1"]);
  });

  test("similar puts the closest first", () {
    // a2: artist (3); b1: album (1); c1: genre (2).
    expect(run(PlaylistCriterion.similar), ["a1", "a2", "c1", "b1"]);
  });

  test("untagged tracks never match, several seeds combine", () {
    expect(run(PlaylistCriterion.genre, seeds: [none]), ["n"]);
    expect(run(PlaylistCriterion.genre, seeds: [a1, b1]), [
      "a1",
      "b1",
      ...run(PlaylistCriterion.genre, seeds: [a1, b1]).skip(2),
    ]);
    expect(
      run(PlaylistCriterion.genre, seeds: [a1, b1]).toSet(),
      {"a1", "b1", "c1", "d1"},
    );
  });

  test("the limit counts the seeds, no seeds make nothing", () {
    expect(run(PlaylistCriterion.similar, limit: 2), ["a1", "a2"]);
    expect(run(PlaylistCriterion.similar, seeds: []), isEmpty);
  });

  test("featured and joint credits count as the artist", () {
    const f1 = TrackTags("f1", artist: "Z feat. A");
    const f2 = TrackTags("f2", artist: "B & A");
    final result = PlaylistGenerator.generate(
      library: [a1, f1, f2, b1],
      seeds: [a1],
      criterion: PlaylistCriterion.artist,
      random: Random(1),
    );
    expect(result.toSet(), {"a1", "f1", "f2"});
  });

  test("similar also counts years close to a seed's", () {
    const s = TrackTags("s", artist: "S", year: 1990);
    const near = TrackTags("near", artist: "N", year: 1992);
    const far = TrackTags("far", artist: "F", year: 2010);
    expect(
      PlaylistGenerator.generate(
        library: [s, near, far],
        seeds: [s],
        criterion: PlaylistCriterion.similar,
      ),
      ["s", "near"],
    );
  });

  test("more played tracks come first among equal matches", () {
    const x = TrackTags("x", artist: "A");
    const y = TrackTags("y", artist: "A");
    final result = PlaylistGenerator.generate(
      library: [a1, x, y],
      seeds: [a1],
      criterion: PlaylistCriterion.artist,
      playsOf: (path) => path == "y" ? 5 : 0,
    );
    expect(result, ["a1", "y", "x"]);
  });

  test("the local backend generates through the interface", () async {
    final PlaylistBackend backend = LocalPlaylistBackend(
      library,
      random: Random(1),
    );
    expect(
      await backend.generate(seeds: [a1], criterion: PlaylistCriterion.artist),
      ["a1", "a2"],
    );
  });

  group("server backend", () {
    final local = LocalPlaylistBackend(library, random: Random(1));

    test(
      "the server's similar tracks come after the seeds, then local",
      () async {
        final backend = ServerPlaylistBackend(
          (seeds, {limit = 50}) async => ["srv1", "srv2"],
          local,
        );
        expect(
          await backend.generate(
            seeds: [a1],
            criterion: PlaylistCriterion.similar,
          ),
          ["a1", "srv1", "srv2", "a2", "c1", "b1"],
        );
      },
    );

    test("the limit counts them all", () async {
      final backend = ServerPlaylistBackend(
        (seeds, {limit = 50}) async => ["srv1", "srv2"],
        local,
      );
      expect(
        await backend.generate(
          seeds: [a1],
          criterion: PlaylistCriterion.similar,
          limit: 2,
        ),
        ["a1", "srv1"],
      );
    });

    test("a failing server or another criterion is local only", () async {
      final failing = ServerPlaylistBackend(
        (seeds, {limit = 50}) async => throw StateError("down"),
        local,
      );
      expect(
        await failing.generate(
          seeds: [a1],
          criterion: PlaylistCriterion.similar,
        ),
        ["a1", "a2", "c1", "b1"],
      );
      final never = ServerPlaylistBackend(
        (seeds, {limit = 50}) async => fail("asked"),
        local,
      );
      expect(
        await never.generate(seeds: [a1], criterion: PlaylistCriterion.artist),
        ["a1", "a2"],
      );
    });
  });
}
