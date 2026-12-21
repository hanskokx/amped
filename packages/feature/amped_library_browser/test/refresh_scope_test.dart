import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/src/classes/refresh_scope.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TrackTags episode(String source, String id, String show) =>
      TrackTags(SourceLocation.build(source, id), album: show);

  final tracks = [
    episode("feed-1", "1", "One"),
    episode("feed-1", "2", "One"),
    episode("feed-2", "1", "Two"),
  ];

  test("one source refreshes itself", () {
    final scope = refreshScope(
      source: const LibrarySource(id: "feed-1", label: "One", podcast: true),
      tracks: tracks,
    );
    expect(scope, {"feed-1"});
  });

  test("a combined source refreshes the sources it lists", () {
    final scope = refreshScope(
      source: const LibrarySource(
        id: "all:podcasts",
        label: "All",
        podcast: true,
      ),
      tracks: tracks,
    );
    expect(scope, {"feed-1", "feed-2"});
  });

  test("a combined source refreshes only the podcasts picked", () {
    final scope = refreshScope(
      source: const LibrarySource(
        id: "all:podcasts",
        label: "All",
        podcast: true,
      ),
      tracks: tracks,
      pickedPodcasts: {"Two"},
    );
    expect(scope, {"feed-2"});
  });

  test("a playlist and a statistics list have nothing to refresh", () {
    expect(
      refreshScope(
        source: const LibrarySource(id: "pl", label: "P", playlistId: 1),
        tracks: tracks,
      ),
      isEmpty,
    );
    expect(
      refreshScope(
        source: const LibrarySource(
          id: "stats",
          label: "S",
          playList: PlayList.mostPlayed,
        ),
        tracks: tracks,
      ),
      isEmpty,
    );
    expect(refreshScope(source: null, tracks: tracks), isEmpty);
  });

  test("a source that can't be refreshed is left out", () {
    final scope = refreshScope(
      source: const LibrarySource(id: localSourceId, label: "Local"),
      tracks: tracks,
      canRefresh: (id) => id != localSourceId,
    );
    expect(scope, isEmpty);
  });
}
