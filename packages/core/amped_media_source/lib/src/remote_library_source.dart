import "dart:async";

import "package:meta/meta.dart";

import "track_tags.dart";

/// Where a source is and who it signs in as: what a [RemoteLibrarySource] is
/// built from. The password (or token) is handed over separately, from the
/// secure store.
class SourceConnection {
  const SourceConnection({
    required this.id,
    required this.server,
    required this.user,
  });

  /// The source's stable id, which names its tracks.
  final String id;

  /// The server's address: `https://music.example.com`.
  final String server;
  final String user;
}

/// Opens the connection to a source of one type.
typedef RemoteLibrarySourceFactory =
    RemoteLibrarySource Function(SourceConnection connection, String password);

/// The tracks of one remote source: what each source type provides.
abstract class RemoteLibrarySource {
  /// Throws when the server can't be reached or refuses the sign-in.
  Future<void> check();

  /// Hands every track to [add], a page at a time.
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  );

  /// The URL that plays the item [id], signed for now.
  FutureOr<String> streamUrl(String id);

  /// The URL of the picture of the item [id], or null when the server has
  /// none to give by id (the library's own tracks may know one).
  FutureOr<String?> coverUrl(String id) => null;

  /// Hands every video to [add], a page at a time. Most servers have none.
  Future<void> loadVideos(
    void Function(List<TrackTags> videos) add,
    bool Function() isCancelled,
  ) async {}

  void close();
}

/// The most stars an item can be rated with.
const maxRating = 5;

/// A server's rating on a scale of 0 to [outOf] as 1 to [maxRating] stars,
/// or null when [value] says the item isn't rated.
int? ratingStars(Object? value, {num outOf = maxRating}) {
  if (value is! num || value <= 0) return null;
  return (value * maxRating / outOf).round().clamp(1, maxRating);
}

/// A [RemoteLibrarySource] whose server keeps the user's ratings. They are
/// read with the items, as [TrackTags.rating].
abstract interface class StoresRatings {
  /// Rates the item [id] with [stars] (1 to [maxRating]; 0 removes the
  /// rating). [ratingId] is the item's [TrackTags.ratingId]. Throws when it
  /// can't.
  Future<void> setRating(String id, int stars, {String? ratingId});
}

/// A [RemoteLibrarySource] whose server can say which tracks sound like
/// another.
abstract interface class SuggestsSimilarTracks {
  /// The ids of at most [limit] tracks like the item [id], the closest
  /// first. [ratingId] is the item's [TrackTags.ratingId]. Throws when the
  /// server can't say.
  Future<List<String>> similarTo(String id, {String? ratingId, int limit});
}

/// A [RemoteLibrarySource] whose server has playlists of videos.
abstract interface class HasVideoPlaylists {
  /// The playlists, each with the paths of its items, by name.
  Future<Map<String, List<String>>> loadVideoPlaylists();
}

/// A playlist of music that a server keeps: its id there and its name.
typedef ServerPlaylist = ({String id, String name, bool smart});

/// A [RemoteLibrarySource] whose server has playlists of music.
abstract interface class HasMusicPlaylists {
  /// The playlists, without their tracks.
  Future<List<ServerPlaylist>> loadPlaylists();

  /// The tracks of the playlist [id], in the server's order.
  Future<List<TrackTags>> loadPlaylistTracks(String id);

  /// Puts the tracks with [ratingIds] (their `TrackTags.ratingId`) at the end
  /// of the playlist [id]. A smart playlist takes none.
  Future<void> addToPlaylist(String id, List<String> ratingIds);
}

/// A [RemoteLibrarySource] whose server keeps where the user stopped playing.
abstract interface class ResumesPlayback {
  /// Where the user stopped the item [id], or null when it was not started,
  /// is finished or the server doesn't say.
  Future<Duration?> resumePosition(String id);
}

/// A bookmark of a position that a server keeps.
@immutable
class ServerBookmark {
  const ServerBookmark({
    required this.key,
    required this.itemId,
    required this.position,
    this.title = "",
    this.note = "",
  });

  /// What names the bookmark on its server. It holds the position as the
  /// server words it, so a bookmark that moved has another key.
  final String key;

  /// The item it is in, as in the item's [TrackTags.path].
  final String itemId;

  /// Where in the item it is.
  final Duration position;

  /// Its own title, or the item's where bookmarks have none; may be empty.
  final String title;

  /// The user's note, or "" where the server keeps none.
  final String note;
}

/// Names [user] of [server], without the login that the address may hold.
String ownerOfBookmarks(String server, String user) {
  final uri = Uri.tryParse(server);
  final address = uri == null || uri.userInfo.isEmpty
      ? server
      : uri.replace(userInfo: "").toString();
  return "$address $user";
}

/// A [RemoteLibrarySource] whose server keeps the user's bookmarks of
/// positions.
abstract interface class StoresBookmarks {
  /// Whether an item has at most one bookmark, so that a new one replaces it.
  bool get onePerItem;

  /// Whether a bookmark has a title of its own there, and a note. What the
  /// server doesn't keep says nothing about what the user wrote here.
  bool get keepsTitles;
  bool get keepsNotes;

  /// Whose bookmarks the last [bookmarks] gave: a server and a user of it, as
  /// [ownerOfBookmarks] words them. What was synced with one says nothing of
  /// those of another.
  String get bookmarksOwner;

  /// Whether the server has the item [itemId] and lets the user have it, asked
  /// anew. Throws when it can't say. A bookmark that is gone was only removed
  /// there if its item is not gone too.
  Future<bool> hasItem(String itemId);

  /// Whether the server keeps bookmarks of the item [itemId]. Throws when it
  /// can't say.
  Future<bool> bookmarksItem(String itemId);

  /// Every bookmark of the user whose place in an item is known; the others
  /// are in [unplacedKeys]. Throws when the server can't be read or its answer
  /// is not understood, so an empty list means that it has none.
  Future<List<ServerBookmark>> bookmarks();

  /// The keys of the bookmarks that the last [bookmarks] left out: the server
  /// has them, but not where in an item they are. They are not gone, so
  /// nothing may be removed for want of them.
  Set<String> get unplacedKeys;

  /// Keeps a bookmark at [position] of the item [itemId] and returns its key.
  /// One that is there already takes the [title] and [note], as far as the
  /// server keeps them. With [key] it is the bookmark of that key that takes
  /// them, wherever in its second it is. Throws when it can't.
  Future<String> putBookmark(
    String itemId,
    Duration position, {
    required String title,
    required String note,
    String? key,
  });

  /// Removes the bookmark [key]. Does nothing when the server no longer has
  /// it, or has the item's bookmark at another position by now. Throws when it
  /// can't.
  Future<void> deleteBookmark(String key);
}

/// A [RemoteLibrarySource] whose server also has audiobooks.
abstract interface class HasBooks {
  /// Hands every audiobook (each audio file a track) to [add], a book at a
  /// time.
  Future<void> loadBooks(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  );
}

/// A [RemoteLibrarySource] that is told how far the user got in its items.
abstract interface class ReportsProgress {
  /// Tells the server that the user got to [position] of the [duration] long
  /// item [id], or finished it. Throws when it can't.
  Future<void> reportProgress(
    String id,
    Duration position,
    Duration duration, {
    required bool finished,
  });
}

/// A [RemoteLibrarySource] whose sign-in changes while it is used (an OAuth token
/// that was refreshed): the manager saves [refreshedPassword] after using it.
abstract interface class RefreshesCredentials {
  /// The new text for the saved password, or null when nothing changed.
  String? get refreshedPassword;
}

/// A [RemoteLibrarySource] whose server can unsubscribe from a podcast it
/// holds.
abstract interface class UnsubscribesFromPodcasts {
  /// Removes the podcast [podcastId] from the server, for everyone who uses
  /// it, and its episode files too with [deleteFiles]. Throws when the server
  /// refuses.
  Future<void> unsubscribePodcast(
    String podcastId, {
    required bool deleteFiles,
  });
}

/// A [RemoteLibrarySource] whose server can be asked to look at its podcasts'
/// feeds for new episodes.
abstract interface class ChecksForNewEpisodes {
  /// Checks the feeds of the podcasts [podcastIds], or of all of them. What is
  /// found is listed once the server has downloaded it.
  Future<void> checkForNewEpisodes({Set<String>? podcastIds});
}

/// A [RemoteLibrarySource] whose server can subscribe to a podcast feed.
abstract interface class SubscribesToPodcasts {
  /// Subscribes the server to the podcast [title] from the feed at
  /// [feedUrl]. Throws when the server has no place for podcasts, already
  /// has the feed, or can't subscribe.
  Future<void> subscribePodcast(String title, String feedUrl);
}
