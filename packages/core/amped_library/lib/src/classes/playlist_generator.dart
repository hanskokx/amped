import "dart:math";

import "../cache/tag_cache.dart";

/// What a generated playlist has in common with its seed tracks.
enum PlaylistCriterion {
  /// Tracks by an artist of the seeds.
  artist,

  /// Tracks of an album of the seeds.
  album,

  /// Tracks in a genre of the seeds.
  genre,

  /// Tracks that share an artist, an album or a genre with the seeds, the
  /// ones that share the most first.
  similar,
}

/// Where a generated playlist's tracks come from. The local implementation
/// ([LocalPlaylistBackend]) uses the Media Library's tags; a remote source
/// that can suggest similar tracks itself (Plex, for one) can implement this
/// too and be asked first.
abstract interface class PlaylistBackend {
  /// The locations of the playlist for [seeds], the seeds first, at most
  /// [limit] in all.
  Future<List<String>> generate({
    required List<TrackTags> seeds,
    required PlaylistCriterion criterion,
    int limit,
  });
}

/// A [PlaylistBackend] that works from the tags of [library] and, when given,
/// how often each track was played.
class LocalPlaylistBackend implements PlaylistBackend {
  const LocalPlaylistBackend(this.library, {this.playsOf, this.random});

  final Iterable<TrackTags> library;
  final int Function(String location)? playsOf;
  final Random? random;

  @override
  Future<List<String>> generate({
    required List<TrackTags> seeds,
    required PlaylistCriterion criterion,
    int limit = PlaylistGenerator.defaultLimit,
  }) async => PlaylistGenerator.generate(
    library: library,
    seeds: seeds,
    criterion: criterion,
    limit: limit,
    random: random,
    playsOf: playsOf,
  );
}

/// A [PlaylistBackend] that asks the servers of the seeds which tracks sound
/// like them ([similarTo]) for [PlaylistCriterion.similar], then fills the
/// rest from [fallback]. Other criteria, and servers that can't say, go to
/// [fallback] alone.
class ServerPlaylistBackend implements PlaylistBackend {
  const ServerPlaylistBackend(this.similarTo, this.fallback);

  final Future<List<String>> Function(List<String> seeds, {int limit})
  similarTo;
  final PlaylistBackend fallback;

  @override
  Future<List<String>> generate({
    required List<TrackTags> seeds,
    required PlaylistCriterion criterion,
    int limit = PlaylistGenerator.defaultLimit,
  }) async {
    final local = await fallback.generate(
      seeds: seeds,
      criterion: criterion,
      limit: limit,
    );
    if (criterion != PlaylistCriterion.similar) return local;
    List<String> remote;
    try {
      remote = await similarTo([for (final s in seeds) s.path], limit: limit);
    } on Object {
      return local;
    }
    return {
      for (final seed in seeds) seed.path,
      ...remote,
      ...local,
    }.take(max(limit, 0)).toList();
  }
}

/// Builds playlists from the Media Library's tags and some seed tracks.
class PlaylistGenerator {
  const PlaylistGenerator._();

  /// How many tracks a generated playlist has at most, the seeds included.
  static const defaultLimit = 50;

  /// The playlist for [seeds]: the seeds themselves, then the tracks of
  /// [library] that match [criterion], at most [limit] in all. The matches
  /// are in random order ([random]); for [PlaylistCriterion.similar] the
  /// closer ones come before the others, and among equally close ones the
  /// more played ([playsOf]) come first. Artists named in a "feat." credit
  /// count as artists of the track, and for similar a year within
  /// [yearRange] of a seed's counts too.
  static List<String> generate({
    required Iterable<TrackTags> library,
    required List<TrackTags> seeds,
    required PlaylistCriterion criterion,
    int limit = defaultLimit,
    Random? random,
    int Function(String location)? playsOf,
  }) {
    if (seeds.isEmpty) return const [];
    final seedPaths = {for (final seed in seeds) seed.path};
    final artists = {for (final s in seeds) ...artistKeys(s.artist)};
    final years = {for (final s in seeds) ?s.year};
    final albums = {for (final s in seeds) ?_key(s.album)};
    final genres = {
      for (final s in seeds)
        for (final genre in s.genres) ?_key(genre),
    };

    int score(TrackTags track) {
      final byArtist = artistKeys(track.artist).any(artists.contains);
      final year = track.year;
      final byYear =
          year != null && years.any((y) => (y - year).abs() <= yearRange);
      final byAlbum = albums.contains(_key(track.album));
      final byGenre = track.genres.any((g) => genres.contains(_key(g)));
      return switch (criterion) {
        PlaylistCriterion.artist => byArtist ? 1 : 0,
        PlaylistCriterion.album => byAlbum ? 1 : 0,
        PlaylistCriterion.genre => byGenre ? 1 : 0,
        PlaylistCriterion.similar =>
          (byArtist ? 3 : 0) +
              (byGenre ? 2 : 0) +
              (byAlbum ? 1 : 0) +
              (byYear ? 1 : 0),
      };
    }

    final matches = [
      for (final track in library)
        if (!seedPaths.contains(track.path) && score(track) > 0)
          (track: track, score: score(track)),
    ]..shuffle(random);
    // The sort is stable, so ties stay in the shuffled order.
    _sortByScore(matches, playsOf);
    return [
      for (final seed in seeds) seed.path,
      for (final match in matches) match.track.path,
    ].take(max(limit, 0)).toList();
  }

  /// How many years apart tracks may be to count as of the same time.
  static const yearRange = 3;

  static final _split = RegExp(
    r"\s+(?:feat\.?|ft\.?|featuring|with)\s+|\s*[,;&/]\s*|\s+x\s+",
    caseSensitive: false,
  );

  /// The normalized names in an artist credit, such as "A feat. B" or
  /// "A & B": each of them.
  static Set<String> artistKeys(String? credit) => {
    for (final part
        in (credit ?? "").replaceAll(RegExp(r"[()\[\]]"), " ").split(_split))
      ?_key(part),
  };

  static void _sortByScore(
    List<({TrackTags track, int score})> list, [
    int Function(String location)? playsOf,
  ]) {
    // List.sort is not guaranteed stable; keep the shuffled index as the
    // tie-breaker.
    final order = {for (var i = 0; i < list.length; i++) list[i].track.path: i};
    list.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byPlays = (playsOf?.call(b.track.path) ?? 0).compareTo(
        playsOf?.call(a.track.path) ?? 0,
      );
      return byPlays != 0
          ? byPlays
          : order[a.track.path]!.compareTo(order[b.track.path]!);
    });
  }

  static String? _key(String? value) {
    final trimmed = value?.trim().toLowerCase();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
