import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync("library_test");
    for (final name in ["a/one.mp3", "a/two.flac", "b/three.ogg", "b/n.txt"]) {
      File("${dir.path}/$name")
        ..createSync(recursive: true)
        ..writeAsStringSync("x");
    }
  });

  tearDown(() => dir.deleteSync(recursive: true));

  /// Reads tags from the file name, and records which files it read.
  MediaLibrary make({List<String>? reads}) => MediaLibrary(
    readTags: (files) async {
      reads?.addAll(files);
      return [
        for (final file in files)
          file.endsWith("three.ogg")
              ? null
              : TrackTags(
                  file,
                  artist: file.endsWith("one.mp3") ? "Alpha" : "Beta",
                  album: file.endsWith("one.mp3") ? "First" : "Second",
                  title: file.split("/").last,
                ),
      ];
    },
  );

  test(
    "adds the audio files of a folder, listing unreadable ones too",
    () async {
      final library = make();
      await library.add([dir.path]);
      expect(library.tracks.length, 3);
      expect(library.artists, ["Alpha", "Beta"]);
      expect(library.albums(artist: "Alpha"), ["First"]);
    },
  );

  test("searches artist, album, title and file name", () async {
    final library = make();
    await library.add([dir.path]);
    expect(library.search(query: "alpha first").length, 1);
    expect(library.search(query: "THREE").length, 1);
    expect(library.search(artist: "Alpha").length, 1);
    expect(library.search(album: "Second").length, 1);
    expect(library.search(query: "nothing"), isEmpty);
  });

  test("parses collaborators into artist entries when enabled", () async {
    final path = "${dir.path}/a/one.mp3";
    final library = MediaLibrary(
      readTags: (files) async => [
        for (final file in files)
          TrackTags(
            file,
            artist:
                "Lead feat. Guest & Duo x Trio and Quartet, Quintet; Sextet",
            album: "Collaboration",
          ),
      ],
    );
    await library.add([path]);

    expect(
      library.artists,
      ["Lead feat. Guest & Duo x Trio and Quartet, Quintet; Sextet"],
    );
    expect(
      library.artistsFor(parseCollaborators: true),
      ["Guest & Duo", "Lead", "Quartet", "Quintet", "Sextet", "Trio"],
    );
    expect(
      library.artistsFor(parseCollaborators: true, splitAmpersands: true),
      ["Duo", "Guest", "Lead", "Quartet", "Quintet", "Sextet", "Trio"],
    );
    expect(
      MediaLibrary.artistNames(
        "Above & Beyond",
        parseCollaborators: true,
      ),
      ["Above & Beyond"],
    );
    expect(
      MediaLibrary.artistNames(
        "Above & Beyond",
        parseCollaborators: true,
        splitAmpersands: true,
      ),
      ["Above", "Beyond"],
    );
    expect(
      library.albums(artist: "Guest & Duo", parseCollaborators: true),
      ["Collaboration"],
    );
    expect(
      library.search(artist: "Guest & Duo", parseCollaborators: true),
      hasLength(1),
    );
    expect(
      library.albums(
        artist: "Guest",
        parseCollaborators: true,
        splitAmpersands: true,
      ),
      ["Collaboration"],
    );
    expect(
      library.search(
        artist: "Guest",
        parseCollaborators: true,
        splitAmpersands: true,
      ),
      hasLength(1),
    );
    expect(
      library.tracks.single.artist,
      "Lead feat. Guest & Duo x Trio and Quartet, Quintet; Sextet",
    );
  });

  test("can leave out artists who only appear as guests", () async {
    const artists = ["Lead", "Lead feat. Second", "second", "Lead & Guest"];
    var next = 0;
    final library = MediaLibrary();
    await library.fill(
      (add, _) async => add([
        for (final artist in artists)
          TrackTags("${next++}", artist: artist, title: "Song $artist"),
      ]),
    );

    expect(library.guestOnlyArtists(splitAmpersands: true), {"guest"});
    expect(
      library.artistsFor(
        parseCollaborators: true,
        splitAmpersands: true,
        hideGuestOnly: true,
      ),
      ["Lead", "Second"],
    );
    expect(
      library.artistsMatching(
        "guest",
        parseCollaborators: true,
        splitAmpersands: true,
        hideGuestOnly: true,
      ),
      ["Lead"],
    );
    // The tracks stay findable.
    expect(library.search(query: "guest"), hasLength(1));
    // Without parsing, a tag is one artist and nobody is a guest.
    expect(library.artistsFor(hideGuestOnly: true), library.artists);
  });

  test("keeps the tags in the cache and reads each file once", () async {
    final cache = MemoryTagCache();
    final reads = <String>[];
    final library = make(reads: reads);
    await library.open(cache);
    await library.add([dir.path]);
    // The tags went to the cache, the membership to the library table.
    expect(cache.rows.length, 2);
    expect(cache.library.length, 3);

    reads.clear();
    await library.add([dir.path]);
    // Everything is in the library already: nothing is read or added again.
    expect(reads, isEmpty);
    expect(library.tracks, hasLength(3));
    expect(cache.library, hasLength(3));
  });

  test("skips files already in the library, and repeats in one add", () async {
    final reads = <String>[];
    final library = make(reads: reads);
    await library.add(["${dir.path}/a/one.mp3"]);
    reads.clear();
    await library.add([
      "${dir.path}/a/one.mp3",
      "${dir.path}/a/two.flac",
      "${dir.path}/a/two.flac",
      dir.path,
    ]);
    expect(reads.map((r) => r.split("/").last), ["two.flac", "three.ogg"]);
    expect(library.tracks, hasLength(3));
  });

  test("is there on the next start, without reading the files", () async {
    final cache = MemoryTagCache();
    final first = make();
    await first.open(cache);
    await first.add([dir.path]);

    final reads = <String>[];
    final again = make(reads: reads);
    await again.open(cache);
    expect(again.tracks.length, 3);
    expect(again.artists, ["Alpha", "Beta"]);
    // Only the file with no tags is read again.
    expect(reads.map((r) => r.split("/").last), ["three.ogg"]);
  });

  test("removing and clearing update the library table", () async {
    final cache = MemoryTagCache();
    final library = make();
    await library.open(cache);
    await library.add([dir.path]);
    await library.remove(["${dir.path}/a/one.mp3"]);
    expect(library.tracks.length, 2);
    expect(cache.library.length, 2);
    await library.clear();
    expect(library.isEmpty, isTrue);
    expect(cache.library, isEmpty);
  });

  test("refresh reads edited tags again into the cache", () async {
    final cache = MemoryTagCache();
    final library = make();
    await library.open(cache);
    await library.add([dir.path]);
    cache.rows.clear();
    await library.refresh(["${dir.path}/a/one.mp3"]);
    expect(cache.rows.keys, ["${dir.path}/a/one.mp3"]);
  });

  test("works in memory without a cache", () async {
    final library = make();
    await library.add([dir.path]);
    expect(library.tracks.length, 3);
  });

  test(
    "cancel stops a scan after its batch and keeps what was added",
    () async {
      for (var i = 0; i < 100; i++) {
        File("${dir.path}/c/$i.mp3")
          ..createSync(recursive: true)
          ..writeAsStringSync("x");
      }
      late MediaLibrary library;
      var reads = 0;
      library = MediaLibrary(
        readTags: (files) async {
          if (reads++ == 0) library.cancel();
          return [for (final f in files) TrackTags(f, title: f)];
        },
      );
      await library.add(["${dir.path}/c"]);
      expect(library.scanning, isFalse);
      expect(reads, 1);
      expect(library.tracks, hasLength(32));

      // Cancelling with no scan running does nothing to the next one.
      library.cancel();
      await library.add(["${dir.path}/c"]);
      expect(library.tracks, hasLength(100));
    },
  );

  test(
    "a big folder is listed while it is still being walked",
    () async {
      for (var i = 0; i < 100; i++) {
        File("${dir.path}/c/$i.mp3")
          ..createSync(recursive: true)
          ..writeAsStringSync("x");
      }
      // What the library holds when each batch of tags is read: the batches
      // before it are already in, so a folder shows its files as they are
      // found instead of all at once at the end.
      final held = <int>[];
      late MediaLibrary library;
      library = MediaLibrary(
        readTags: (files) async {
          held.add(library.tracks.length);
          return [for (final f in files) TrackTags(f, title: f)];
        },
      );
      var told = 0;
      library.addListener(() => told++);
      await library.add(["${dir.path}/c"]);
      expect(held, [0, 32, 64, 96]);
      expect(library.tracks, hasLength(100));
      // Told of each batch, not only of the end.
      expect(told, greaterThan(3));
    },
  );

  Future<MediaLibrary> libraryOf(List<TrackTags> tags) async {
    final folder = Directory("${dir.path}/grouping")..createSync();
    final byPath = <String, TrackTags>{};
    for (final tag in tags) {
      final path = "${folder.path}/${tag.path.split("/").last}";
      File(path).writeAsStringSync("x");
      byPath[path] = TrackTags(
        path,
        artist: tag.artist,
        album: tag.album,
        title: tag.title,
      );
    }
    final library = MediaLibrary(
      readTags: (files) async => [for (final f in files) byPath[f]],
    );
    await library.add([folder.path]);
    return library;
  }

  List<TrackTags> tracksBy(String artist, int count, {String album = "A"}) => [
    for (var i = 0; i < count; i++)
      TrackTags(
        "${dir.path}/a/$artist-$album-$i.mp3",
        artist: artist,
        album: album,
        title: "t$i",
      ),
  ];

  group("artists that differ only by capitalization", () {
    test(
      "are one artist, labeled by the spelling with the most tracks",
      () async {
        final library = await libraryOf([
          ...tracksBy("The xx", 2),
          ...tracksBy("The XX", 3, album: "B"),
        ]);
        expect(library.artists, ["The XX"]);
        expect(library.artistLabel("the xx"), "The XX");
        expect(library.artistsMatching("xx"), ["The XX"]);
        expect(library.search(artist: "The XX"), hasLength(5));
        expect(library.search(artist: "The xx"), hasLength(5));
        expect(library.albums(artist: "The XX"), ["A", "B"]);
      },
    );

    test("a tie goes to the spelling that sorts first", () async {
      final library = await libraryOf([
        ...tracksBy("The xx", 2),
        ...tracksBy("The XX", 2, album: "B"),
      ]);
      expect(library.artists, ["The XX"]);
    });

    test("count after splitting collaborators", () async {
      final library = await libraryOf([
        ...tracksBy("Lead feat. DJ Foo", 1),
        ...tracksBy("dj foo", 3, album: "B"),
        ...tracksBy("DJ Foo", 1, album: "C"),
      ]);
      expect(
        library.artistsFor(parseCollaborators: true),
        ["dj foo", "Lead"],
      );
      expect(
        MediaLibrary.trackIsBy(
              library.tracks.first,
              "LEAD",
              parseCollaborators: true,
            ) ||
            MediaLibrary.trackIsBy(
              library.tracks.last,
              "LEAD",
              parseCollaborators: true,
            ),
        isTrue,
      );
    });
  });

  group("ignoring leading articles when sorting", () {
    test("sortKey skips an article but not a name that is one", () {
      const articles = ["the", "a", "an"];
      expect(MediaLibrary.sortKey("The xx", articles), "xx");
      expect(MediaLibrary.sortKey("A Tribe", articles), "tribe");
      expect(MediaLibrary.sortKey("Theory", articles), "theory");
      expect(MediaLibrary.sortKey("The", articles), "the");
      expect(MediaLibrary.sortKey("The xx"), "the xx");
    });

    test("displayName moves the article to the end", () {
      const articles = ["the", "a", "an"];
      expect(MediaLibrary.displayName("The XX", articles), "XX, The");
      expect(MediaLibrary.displayName("the xx", articles), "xx, the");
      expect(
        MediaLibrary.displayName("A Tribe Called Quest", articles),
        "Tribe Called Quest, A",
      );
      expect(MediaLibrary.displayName("Theory", articles), "Theory");
      expect(MediaLibrary.displayName("The", articles), "The");
      expect(MediaLibrary.displayName("The XX", const []), "The XX");
    });

    test("sorts artists and tracks by the name without the article", () async {
      final library = await libraryOf([
        ...tracksBy("The Apple", 1),
        ...tracksBy("Mango", 1, album: "B"),
        ...tracksBy("Zebra", 1, album: "C"),
      ]);
      expect(library.artists, ["Mango", "The Apple", "Zebra"]);
      expect(library.tracks.map((t) => t.artist), [
        "Mango",
        "The Apple",
        "Zebra",
      ]);
      library.sortArticles = ["The", "A", "An"];
      expect(library.artists, ["The Apple", "Mango", "Zebra"]);
      expect(library.tracks.map((t) => t.artist), [
        "The Apple",
        "Mango",
        "Zebra",
      ]);
      // The names themselves are unchanged.
      expect(library.tracks.first.artist, "The Apple");
    });
  });

  test("a slash splits artists, spaced or not", () {
    List<String> names(String artist) =>
        MediaLibrary.artistNames(artist, parseCollaborators: true);
    expect(names("Guest/Duo"), ["Guest", "Duo"]);
    expect(names("Guest / Duo"), ["Guest", "Duo"]);
    expect(names("Guest w/ Duo"), ["Guest", "Duo"]);
    expect(MediaLibrary.artistNames("Guest/Duo"), ["Guest/Duo"]);
  });

  test("a bullet splits artists, spaced or not", () {
    List<String> names(String artist) =>
        MediaLibrary.artistNames(artist, parseCollaborators: true);
    expect(names("Guest•Duo"), ["Guest", "Duo"]);
    expect(names("Guest • Duo"), ["Guest", "Duo"]);
    expect(MediaLibrary.artistNames("Guest • Duo"), ["Guest • Duo"]);
  });

  test("an x splits artists only with a space on both sides", () {
    List<String> names(String artist) =>
        MediaLibrary.artistNames(artist, parseCollaborators: true);
    for (final whole in ["X-Men '97", "Lil Nas X", "X Ambassadors"]) {
      expect(names(whole), [whole]);
    }
    expect(names("Sigala x Becky Hill"), ["Sigala", "Becky Hill"]);
    expect(names("A X B"), ["A", "B"]);
  });
}
