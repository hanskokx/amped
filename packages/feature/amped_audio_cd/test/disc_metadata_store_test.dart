import "dart:io";
import "dart:typed_data";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:flutter_test/flutter_test.dart";
import "package:sqlite3/sqlite3.dart" as sqlite;

void main() {
  const found = DiscMetadata(
    source: DiscMetadataSource.musicBrainz,
    album: "Kind of Blue",
    artist: "Miles Davis",
    tracks: [DiscTrackInfo(number: 1, title: "So What")],
  );

  group("the SQLite store", () {
    late SqliteDiscMetadataStore store;
    setUp(() => store = SqliteDiscMetadataStore.tryOpen(":memory:")!);
    tearDown(() => store.close());

    test("knows nothing of a disc it never saw", () async {
      expect(await store.load("x"), isNull);
    });

    test("keeps what was found, with the cover", () async {
      await store.saveFound("x", found, cover: Uint8List.fromList([1, 2, 3]));
      final loaded = (await store.load("x"))!;
      expect(loaded.found!.album, "Kind of Blue");
      expect(loaded.found!.track(1)!.title, "So What");
      expect(loaded.cover, [1, 2, 3]);
      expect(loaded.edits.isEmpty, isTrue);
    });

    test(
      "edits and finds are kept apart: one does not erase the other",
      () async {
        await store.saveFound("x", found, cover: Uint8List.fromList([9]));
        await store.saveEdits("x", const DiscEdits(album: "Mine"));
        await store.saveFound("x", found);
        final loaded = (await store.load("x"))!;
        expect(loaded.edits.album, "Mine");
        expect(loaded.cover, [9], reason: "a lookup without a cover keeps it");
        expect(loaded.found!.album, "Kind of Blue");
      },
    );

    test("edits of a disc nothing was found for are kept", () async {
      await store.saveEdits("y", const DiscEdits(album: "Mixtape"));
      final loaded = (await store.load("y"))!;
      expect(loaded.found, isNull);
      expect(loaded.edits.album, "Mixtape");
    });
  });

  test("a store that opens late is used when it has", () async {
    final inner = MemoryDiscMetadataStore();
    var opened = 0;
    final lazy = LazyDiscMetadataStore(() async {
      opened++;
      return inner;
    });
    await lazy.saveEdits("x", const DiscEdits(album: "A"));
    expect((await lazy.load("x"))!.edits.album, "A");
    expect(opened, 1);
  });

  test("a store that cannot open keeps nothing and says nothing", () async {
    final lazy = LazyDiscMetadataStore(() async => null);
    await lazy.saveEdits("x", const DiscEdits(album: "A"));
    expect(await lazy.load("x"), isNull);
  });

  test("what is kept in a file is there the next time", () async {
    final folder = Directory.systemTemp.createTempSync("disc_store");
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = "${folder.path}/discs.sqlite";
    final first = SqliteDiscMetadataStore.tryOpen(path)!;
    await first.saveFound("x", found);
    first.close();

    final second = SqliteDiscMetadataStore.tryOpen(path)!;
    expect((await second.load("x"))!.found!.album, "Kind of Blue");
    second.close();
  });

  test("a place that cannot be opened keeps nothing", () {
    expect(
      SqliteDiscMetadataStore.tryOpen("/nonexistent-folder/discs.sqlite"),
      isNull,
    );
  });

  test("a row that cannot be read is no disc, and writing after closing says nothing", () async {
    final folder = Directory.systemTemp.createTempSync("disc_store");
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = "${folder.path}/discs.sqlite";
    SqliteDiscMetadataStore.tryOpen(path)!.close();
    sqlite.sqlite3.open(path)
      ..execute("INSERT INTO discs (disc_id, found) VALUES ('bad', 'not json')")
      ..close();

    final store = SqliteDiscMetadataStore.tryOpen(path)!;
    expect(await store.load("bad"), isNull);
    store.close();
    // The database is closed: each call fails, is logged and goes on.
    expect(await store.load("bad"), isNull);
    await store.saveFound("bad", found);
    await store.saveEdits("bad", const DiscEdits(album: "A"));
  });

  test(
    "a store that opens late saves what was found, and is closed with the rest",
    () async {
      final inner = MemoryDiscMetadataStore();
      final lazy = LazyDiscMetadataStore(() async => inner);
      await lazy.saveFound("x", found, cover: Uint8List.fromList([4]));
      expect((await lazy.load("x"))!.cover, [4]);
      lazy.close();
      // Closing a store that was never opened opens nothing.
      var opened = 0;
      LazyDiscMetadataStore(() async {
        opened++;
        return inner;
      }).close();
      expect(opened, 0);
    },
  );

  test("a closed database logs and gives nothing instead of failing", () async {
    final store = SqliteDiscMetadataStore.tryOpen(":memory:")!..close();
    expect(await store.load("x"), isNull);
    await store.saveFound("x", found);
    await store.saveEdits("x", const DiscEdits(album: "Mine"));
  });

  test("a database that cannot be opened is no store", () {
    expect(
      SqliteDiscMetadataStore.tryOpen("/nonexistent-folder/amped/discs.db"),
      isNull,
    );
  });
}
