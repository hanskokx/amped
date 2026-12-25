import "package:amped_media_source/amped_media_source.dart";

import "audiobookshelf_client.dart";

/// An Audiobookshelf server's podcasts; the "password" is its API token.
class AudiobookshelfRemote
    implements
        RemoteLibrarySource,
        ResumesPlayback,
        ReportsProgress,
        HasBooks,
        StoresBookmarks,
        SubscribesToPodcasts,
        UnsubscribesFromPodcasts,
        ChecksForNewEpisodes {
  AudiobookshelfRemote(SourceConnection config, String token)
    : _client = AudiobookshelfClient(server: config.server, token: token),
      _id = config.id;

  final AudiobookshelfClient _client;
  final String _id;

  @override
  Future<void> check() => _client.ping();

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) => _client.podcasts(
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
  Future<Duration?> resumePosition(String id) => _client.resumePosition(id);

  @override
  Future<void> loadBooks(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) => _client.books(
    onPage: add,
    isCancelled: isCancelled,
    pathOf: (id) => SourceLocation.build(_id, id),
  );

  @override
  Future<void> reportProgress(
    String id,
    Duration position,
    Duration duration, {
    required bool finished,
  }) => _client.reportProgress(id, position, duration, finished: finished);

  @override
  bool get onePerItem => false;

  @override
  bool get keepsTitles => true;

  @override
  bool get keepsNotes => false;

  @override
  Future<bool> bookmarksItem(String itemId) => _client.bookmarksItem(itemId);

  @override
  Set<String> get unplacedKeys => _unplacedKeys;
  Set<String> _unplacedKeys = const {};

  @override
  Future<List<ServerBookmark>> bookmarks() async {
    final (:userId, :placed, :unplaced) = await _client.bookmarks();
    _unplacedKeys = unplaced;
    _bookmarksOwner = ownerOfBookmarks(_client.server, userId);
    return placed;
  }

  @override
  String get bookmarksOwner => _bookmarksOwner;
  String _bookmarksOwner = "";

  @override
  Future<bool> hasItem(String itemId) =>
      _client.bookmarksItem(itemId, fresh: true);

  /// The [note] is not sent: the server keeps none.
  @override
  Future<String> putBookmark(
    String itemId,
    Duration position, {
    required String title,
    required String note,
    String? key,
  }) => _client.putBookmark(itemId, position, title, key: key);

  @override
  Future<void> deleteBookmark(String key) => _client.deleteBookmark(key);

  @override
  Future<void> subscribePodcast(String title, String feedUrl) =>
      _client.subscribePodcast(title, feedUrl);

  @override
  Future<void> unsubscribePodcast(
    String podcastId, {
    required bool deleteFiles,
  }) => _client.deletePodcast(podcastId, deleteFiles: deleteFiles);

  @override
  Future<void> checkForNewEpisodes({Set<String>? podcastIds}) =>
      _client.checkForNewEpisodes(itemIds: podcastIds);

  @override
  String coverUrl(String id) => _client.coverUrl(id.split("|").first);

  @override
  String streamUrl(String id) => _client.streamUrl(id);

  @override
  void close() => _client.close();
}
