import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

TrackTags _t(
  String path,
  String title, {
  String artist = "Artist",
  String album = "Album",
  int? seconds,
}) => TrackTags(
  path,
  title: title,
  artist: artist,
  album: album,
  duration: seconds == null ? null : Duration(seconds: seconds),
);

SourceTracks _s(String id, List<TrackTags> tracks) =>
    SourceTracks(sourceId: id, label: id.toUpperCase(), tracks: tracks);

void main() {
  group("CombinedTracks", () {
    test("combines the same track across sources, first source stands", () {
      final combined = CombinedTracks.of([
        _s("a", [_t("a/1", "Song")]),
        _s("b", [_t("b/1", "Song"), _t("b/2", "Other")]),
      ]);
      expect(combined.items, hasLength(2));
      expect(combined.tracks.map((t) => t.path), ["a/1", "b/2"]);
      final item = combined.itemAt("b/1")!;
      expect(item.hasChoice, isTrue);
      expect(item.variants.map((v) => v.sourceId), ["a", "b"]);
      expect(combined.itemAt("a/1"), same(item));
    });

    test("ignores case, accents, punctuation and spacing", () {
      final combined = CombinedTracks.of([
        _s("a", [_t("a/1", "Café del Mar!", artist: "DJ  Beta")]),
        _s("b", [_t("b/1", "cafe del mar", artist: "dj-beta")]),
      ]);
      expect(combined.items, hasLength(1));
    });

    test("keeps tracks of different albums or titles apart", () {
      final combined = CombinedTracks.of([
        _s("a", [_t("a/1", "Song", album: "One")]),
        _s("b", [_t("b/1", "Song", album: "Two")]),
      ]);
      expect(combined.items, hasLength(2));
    });

    test("keeps tracks with clearly different lengths apart", () {
      final combined = CombinedTracks.of([
        _s("a", [_t("a/1", "Song", seconds: 200)]),
        _s("b", [
          _t("b/1", "Song", seconds: 203),
          _t("b/2", "Song", seconds: 400),
        ]),
      ]);
      expect(combined.items, hasLength(2));
      expect(combined.itemAt("a/1")!.variants, hasLength(2));
      expect(combined.itemAt("b/2")!.hasChoice, isFalse);
    });

    test("never combines tracks without a title or within one source", () {
      final combined = CombinedTracks.of([
        _s("a", [const TrackTags("a/1"), _t("a/2", "Song"), _t("a/3", "Song")]),
        _s("b", [const TrackTags("b/1")]),
      ]);
      expect(combined.items, hasLength(4));
    });
  });

  group("SourceChoiceResolver", () {
    final combined = CombinedTracks.of([
      _s("a", [_t("a/1", "One"), _t("a/2", "Two"), _t("a/3", "Three")]),
      _s("b", [_t("b/1", "One"), _t("b/2", "Two"), _t("b/4", "Four")]),
    ]);

    test("passes through paths that need no choice, without asking", () async {
      var asked = 0;
      final resolver = SourceChoiceResolver(
        itemAt: combined.itemAt,
        ask: (_) async {
          asked++;
          return null;
        },
      );
      expect(await resolver.resolve(["a/3", "b/4", "elsewhere"]), [
        "a/3",
        "b/4",
        "elsewhere",
      ]);
      expect(asked, 0);
    });

    test("asks per item and uses the chosen source's path", () async {
      final requests = <SourcePromptRequest>[];
      final resolver = SourceChoiceResolver(
        itemAt: combined.itemAt,
        ask: (request) async {
          requests.add(request);
          return ChosenSource(requests.length == 1 ? "b" : "a");
        },
      );
      expect(await resolver.resolve(["a/1", "a/2"]), ["b/1", "a/2"]);
      expect(requests.map((r) => r.remaining), [1, 0]);
    });

    test("remembering applies to the rest of the action only", () async {
      var asked = 0;
      final resolver = SourceChoiceResolver(
        itemAt: combined.itemAt,
        ask: (_) async {
          asked++;
          return const ChosenSource("b", remember: true);
        },
      );
      expect(await resolver.resolve(["a/1", "a/2", "a/3"]), [
        "b/1",
        "b/2",
        "a/3",
      ]);
      expect(asked, 1);
      await resolver.resolve(["a/1"]);
      expect(asked, 2);
    });

    test("cancelling gives null, and duplicates of an item collapse", () async {
      final cancelling = SourceChoiceResolver(
        itemAt: combined.itemAt,
        ask: (_) async => null,
      );
      expect(await cancelling.resolve(["a/1"]), isNull);
      final resolver = SourceChoiceResolver(
        itemAt: combined.itemAt,
        ask: (_) async => const ChosenSource("a"),
      );
      expect(await resolver.resolve(["a/1", "b/1"]), ["a/1"]);
    });

    test("a preferred source is used without asking", () async {
      final resolver = SourceChoiceResolver(
        itemAt: combined.itemAt,
        ask: (_) async => fail("should not ask"),
      );
      expect(await resolver.resolve(["a/1", "a/2"], preferredSourceId: "b"), [
        "b/1",
        "b/2",
      ]);
    });
  });

  group("CombinedItem.best", () {
    CombinedItem item(List<TrackTags> copies) => CombinedItem([
      for (var i = 0; i < copies.length; i++)
        SourcedTrack(sourceId: "s$i", label: "S$i", tags: copies[i]),
    ]);

    test("is the copy with the higher bitrate, then sample rate", () {
      expect(
        item([
          const TrackTags("a", bitrate: 128),
          const TrackTags("b", bitrate: 320),
        ]).best?.sourceId,
        "s1",
      );
      expect(
        item([
          const TrackTags("a", bitrate: 900, sampleRate: 44100),
          const TrackTags("b", bitrate: 900, sampleRate: 96000),
        ]).best?.sourceId,
        "s1",
      );
    });

    test("is none when the copies tie or say nothing", () {
      expect(
        item([const TrackTags("a"), const TrackTags("b")]).best,
        isNull,
      );
      expect(
        item([
          const TrackTags("a", bitrate: 320),
          const TrackTags("b", bitrate: 320),
        ]).best,
        isNull,
      );
    });
  });
}
