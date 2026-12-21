import "dart:convert";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  const found = DiscMetadata(
    source: DiscMetadataSource.musicBrainz,
    album: "Kind of Blue",
    artist: "Miles Davis",
    year: 1959,
    releaseId: "r1",
    tracks: [
      DiscTrackInfo(number: 1, title: "So What"),
      DiscTrackInfo(number: 2, title: "Freddie Freeloader"),
    ],
  );

  test("an edited field wins, an untouched one follows what is found", () {
    const edits = DiscEdits(
      album: "Kind Of Blue (Legacy)",
      tracks: {1: TrackEdit(title: "So What (Take 2)")},
    );
    final shown = edits.applyTo(found);
    expect(shown.album, "Kind Of Blue (Legacy)");
    expect(shown.artist, "Miles Davis");
    expect(shown.track(1)!.title, "So What (Take 2)");
    expect(shown.track(2)!.title, "Freddie Freeloader");

    const refound = DiscMetadata(
      source: DiscMetadataSource.musicBrainz,
      album: "Something Else",
      artist: "M. Davis",
      tracks: [DiscTrackInfo(number: 2, title: "Freddie")],
    );
    final again = edits.applyTo(refound);
    expect(
      again.album,
      "Kind Of Blue (Legacy)",
      reason: "edits outlast a lookup",
    );
    expect(again.artist, "M. Davis");
    expect(again.track(1)!.title, "So What (Take 2)");
    expect(again.track(2)!.title, "Freddie");
  });

  test("a disc nothing found can be named by hand, track by track", () {
    const nothing = DiscMetadata(source: DiscMetadataSource.none);
    final shown = const DiscEdits(
      tracks: {
        3: TrackEdit(title: "Three"),
        1: TrackEdit(artist: "A"),
      },
    ).applyTo(nothing);
    expect(shown.tracks.map((t) => t.number), [1, 3]);
    expect(shown.track(3)!.title, "Three");
    expect(shown.track(1)!.artist, "A");
  });

  test("merging lays the newer over the older and keeps what it leaves", () {
    const before = DiscEdits(
      album: "A",
      year: 1990,
      tracks: {1: TrackEdit(title: "t1", artist: "x")},
    );
    final after = before.merge(
      const DiscEdits(
        album: "B",
        tracks: {
          1: TrackEdit(title: "t1b"),
          2: TrackEdit(title: "t2"),
        },
      ),
    );
    expect(after.album, "B");
    expect(after.year, 1990);
    expect(after.tracks[1], const TrackEdit(title: "t1b", artist: "x"));
    expect(after.tracks[2]!.title, "t2");
  });

  test("edits and metadata survive being written as JSON", () {
    const edits = DiscEdits(
      album: "A",
      year: 2001,
      tracks: {4: TrackEdit(title: "Four")},
    );
    expect(
      DiscEdits.fromJson(
        jsonDecode(jsonEncode(edits.toJson())) as Map<String, Object?>,
      ),
      edits,
    );
    final read = DiscMetadata.fromJson(
      jsonDecode(jsonEncode(found.toJson())) as Map<String, Object?>,
    );
    expect(read.album, "Kind of Blue");
    expect(read.source, DiscMetadataSource.musicBrainz);
    expect(read.releaseId, "r1");
    expect(read.track(2)!.title, "Freddie Freeloader");
  });

  test("no edits is empty, and changes nothing", () {
    expect(DiscEdits.none.isEmpty, isTrue);
    expect(const DiscEdits(tracks: {1: TrackEdit()}).isEmpty, isTrue);
    expect(identical(DiscEdits.none.applyTo(found), found), isTrue);
  });
}
