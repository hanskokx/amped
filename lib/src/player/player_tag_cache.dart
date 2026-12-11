import "package:amped_media_source/amped_media_source.dart";

import "player_state.dart";

/// What the services built around the player ask of its tag cache.
extension PlayerTagCache on PlayerState {
  /// The tag cache as a [T] (a store of ratings, play counts or how far
  /// episodes were heard), or null when the cache is not one: there is no
  /// cache yet, or it is a test's.
  T? tagCacheAs<T extends Object>() {
    final Object? cache = playlist.tagCache;
    return cache is T ? cache : null;
  }

  /// Keeps the tags of source [tracks] in the tag cache and gives them to the
  /// playlist entries that were waiting for them.
  Future<void> keepSourceTags(List<TrackTags> tracks) async {
    await playlist.tagCache?.store(tracks);
    await playlist.takeSourceTags();
  }
}
