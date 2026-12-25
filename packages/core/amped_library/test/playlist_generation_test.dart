import "dart:math";

import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const tags = {
    "/a.mp3": TrackTags("/a.mp3", artist: "A"),
    "/a2.mp3": TrackTags("/a2.mp3", artist: "A"),
    "/b.mp3": TrackTags("/b.mp3", artist: "B"),
    "/b2.mp3": TrackTags("/b2.mp3", artist: "B"),
    "amped-source://s/1": TrackTags("amped-source://s/1", artist: "A"),
    "amped-source://s/2": TrackTags("amped-source://s/2", artist: "A"),
  };

  Future<MediaLibrary> libraryOf(Iterable<String> paths) async {
    final library = MediaLibrary(
      readTags: (files) async => [for (final file in files) tags[file]],
    );
    await library.add([...paths]);
    return library;
  }

  late MediaLibrary local;
  late MediaLibrary server;

  setUp(() async {
    local = await libraryOf(["/a.mp3", "/a2.mp3", "/b2.mp3"]);
    server = MediaLibrary();
    server.replaceWith([
      tags["amped-source://s/1"]!,
      tags["amped-source://s/2"]!,
    ]);
  });

  PlaylistGeneration generation({
    Future<List<String>> Function(List<String> seeds, {int limit})? similarTo,
    bool Function(String path)? excluded,
  }) => PlaylistGeneration(
    local: local,
    libraryOf: (location) async {
      if (local.tagsOf(location) != null) return local;
      if (location.startsWith("amped-source://")) return server;
      return null;
    },
    similarTo: similarTo ?? (seeds, {limit = 50}) async => const [],
    excluded: excluded,
    random: Random(1),
  );

  test("each item is matched against the library it belongs to", () async {
    expect(
      await generation().generate(["/a.mp3"], PlaylistCriterion.artist),
      ["/a.mp3", "/a2.mp3"],
    );
    expect(
      await generation().generate([
        "amped-source://s/1",
      ], PlaylistCriterion.artist),
      ["amped-source://s/1", "amped-source://s/2"],
    );
  });

  test("a file outside the library is matched by its own tags", () async {
    expect(
      await generation().generate(
        ["/b.mp3"],
        PlaylistCriterion.artist,
        tagsOf: (path) => tags[path],
      ),
      ["/b.mp3", "/b2.mp3"],
    );
  });

  test(
    "a file outside every library is matched against all of the device's",
    () async {
      final folders = await libraryOf(["/b2.mp3"]);
      await local.remove(["/b2.mp3"]);
      final generated =
          await PlaylistGeneration(
            local: local,
            others: () => [folders],
            libraryOf: (location) async => null,
            similarTo: (seeds, {limit = 50}) async => const [],
          ).generate(
            ["/b.mp3"],
            PlaylistCriterion.artist,
            tagsOf: (path) => tags[path],
          );

      expect(generated, ["/b.mp3", "/b2.mp3"]);
    },
  );

  test("an item nothing is known of stays in the result", () async {
    expect(
      await generation().generate([
        "/x.mp3",
        "/a.mp3",
      ], PlaylistCriterion.artist),
      ["/x.mp3", "/a.mp3", "/a2.mp3"],
    );
  });

  test("streams and excluded items are no seeds", () {
    final seeds = generation(excluded: (path) => path == "/b.mp3").seedsOf([
      "http://radio/live",
      "https://radio/live",
      "/b.mp3",
      "/a.mp3",
      "amped-source://s/1",
    ]);
    expect(seeds, ["/a.mp3", "amped-source://s/1"]);
  });

  test("similar asks the server too", () async {
    final generated = await generation(
      similarTo: (seeds, {limit = 50}) async => ["amped-source://s/9"],
    ).generate(["amped-source://s/1"], PlaylistCriterion.similar);
    expect(generated, [
      "amped-source://s/1",
      "amped-source://s/9",
      "amped-source://s/2",
    ]);
  });

  test("a long selection still gets matches", () async {
    final many = [for (var i = 0; i < 60; i++) "/s$i.mp3"];
    final generated = await generation().generate(
      many,
      PlaylistCriterion.artist,
      tagsOf: (path) => TrackTags(path, artist: "A"),
    );
    expect(generated.take(60), many);
    expect(generated.skip(60).toSet(), {"/a.mp3", "/a2.mp3"});
  });
}
