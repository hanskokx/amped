import "package:amped_media_source/amped_media_source.dart";

import "plex_client.dart";

/// A Plex Media Server. The "password" of its login is the server's
/// `X-Plex-Token`; items are named by their part key (`/library/parts/...`),
/// which is what [streamUrl] signs.
class PlexRemote
    implements
        RemoteLibrarySource,
        HasMusicPlaylists,
        HasVideoPlaylists,
        StoresRatings,
        SuggestsSimilarTracks {
  PlexRemote(SourceConnection config, String token)
    : _client = PlexClient(server: config.server, token: token),
      _id = config.id;

  final PlexClient _client;
  final String _id;

  @override
  Future<void> check() => _client.ping();

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) => _client.tracks(
    onPage: add,
    isCancelled: isCancelled,
    pathOf: (key) => SourceLocation.build(_id, key),
  );

  @override
  Future<void> loadVideos(
    void Function(List<TrackTags> videos) add,
    bool Function() isCancelled,
  ) => _client.videos(
    onPage: add,
    isCancelled: isCancelled,
    pathOf: (key) => SourceLocation.build(_id, key),
  );

  @override
  Future<List<ServerPlaylist>> loadPlaylists() => _client.musicPlaylists();

  @override
  Future<List<TrackTags>> loadPlaylistTracks(String id) => _client
      .playlistTracks(id, pathOf: (key) => SourceLocation.build(_id, key));

  @override
  Future<void> addToPlaylist(String id, List<String> ratingIds) =>
      _client.addToPlaylist(id, ratingIds);

  @override
  Future<Map<String, List<String>>> loadVideoPlaylists() =>
      _client.videoPlaylists(pathOf: (key) => SourceLocation.build(_id, key));

  /// Plex rates items by their rating key, not by the part that is played.
  @override
  Future<void> setRating(String id, int stars, {String? ratingId}) {
    if (ratingId == null) {
      throw const PlexException.problem(SourceProblem.notInLibrary);
    }
    return _client.setRating(ratingId, stars);
  }

  @override
  Future<List<String>> similarTo(
    String id, {
    String? ratingId,
    int limit = 50,
  }) async {
    if (ratingId == null) return const [];
    return _client.similarTracks(ratingId, limit: limit);
  }

  @override
  String? coverUrl(String id) => null;

  @override
  String streamUrl(String id) => _client.streamUrl(id);

  @override
  void close() => _client.close();
}
