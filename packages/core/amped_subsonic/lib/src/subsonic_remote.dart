import "package:amped_media_source/amped_media_source.dart";

import "subsonic_client.dart";

/// The Navidrome/Subsonic server of a [RemoteLibrarySource].
class SubsonicRemote
    implements RemoteLibrarySource, StoresRatings, StoresBookmarks {
  SubsonicRemote(SourceConnection config, String password)
    : _client = SubsonicClient(
        server: config.server,
        user: config.user,
        password: password,
      ),
      _id = config.id;

  final SubsonicClient _client;
  final String _id;

  @override
  Future<void> check() => _client.ping();

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) => _client.songs(
    onPage: add,
    isCancelled: isCancelled,
    pathOf: (id) => SourceLocation.build(_id, id),
  );

  @override
  Future<void> loadVideos(
    void Function(List<TrackTags> videos) add,
    bool Function() isCancelled,
  ) async {}

  @override
  Future<void> setRating(String id, int stars, {String? ratingId}) =>
      _client.setRating(id, stars);

  @override
  bool get onePerItem => true;

  /// A bookmark comes with the title of its song.
  @override
  bool get keepsTitles => false;

  @override
  bool get keepsNotes => true;

  @override
  String get bookmarksOwner => ownerOfBookmarks(_client.server, _client.user);

  @override
  Future<bool> hasItem(String itemId) => _client.hasSong(itemId);

  @override
  Future<bool> bookmarksItem(String itemId) async => true;

  @override
  Future<List<ServerBookmark>> bookmarks() => _client.bookmarks();

  /// Always empty: a song's bookmark has its place in the song.
  @override
  Set<String> get unplacedKeys => const {};

  /// The [key] is not needed: a song has one bookmark.
  @override
  Future<String> putBookmark(
    String itemId,
    Duration position, {
    required String title,
    required String note,
    String? key,
  }) => _client.putBookmark(itemId, position, note);

  @override
  Future<void> deleteBookmark(String key) => _client.deleteBookmark(key);

  @override
  String streamUrl(String id) => _client.streamUrl(id);

  @override
  String coverUrl(String id) => _client.coverArtUrl(id);

  @override
  void close() => _client.close();
}
