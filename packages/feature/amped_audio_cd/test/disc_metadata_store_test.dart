import "dart:typed_data";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:flutter_test/flutter_test.dart";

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
