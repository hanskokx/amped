import "package:amped_library/amped_library.dart";

/// What a refresh from the empty space of a Media Library view reads anew.
///
/// Each kind of view declares its scope here, and a view with no scope has no
/// menu: a saved playlist, a statistics list or a list of bookmarks has nothing
/// to read from a server, and a source that [canRefresh] rejects (the local
/// library, which is watched) has nothing to fetch.
///
/// - A source of one server (a movie library, a podcast feed, a book
///   library) refreshes that source.
/// - A combined source (all music, all podcasts) refreshes the sources of the
///   tracks it lists.
/// - A combined podcast source with podcasts picked refreshes only the
///   sources of the picked podcasts' episodes.
///
/// [tracks] are what the view lists, and [pickedPodcasts] the titles picked in
/// it.
Set<String> refreshScope({
  required LibrarySource? source,
  required Iterable<TrackTags> tracks,
  Set<String> pickedPodcasts = const {},
  bool Function(String sourceId)? canRefresh,
}) {
  if (source == null ||
      source.playlistId != null ||
      source.serverPlaylist != null ||
      source.playList != null ||
      source.bookmarks != null) {
    return const {};
  }
  final Set<String> ids;
  if (source.id.startsWith("all:")) {
    final scoped = source.podcast && pickedPodcasts.isNotEmpty
        ? tracks.where((t) => pickedPodcasts.contains(t.album))
        : tracks;
    ids = LibrarySourceManager.sourcesOf(scoped.map((t) => t.path));
  } else {
    ids = {source.id};
  }
  return {
    for (final id in ids)
      if (canRefresh?.call(id) ?? true) id,
  };
}
