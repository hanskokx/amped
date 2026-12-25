import "dart:math";

import "package:amped_media_source/amped_media_source.dart";

import "../files/media_files.dart";
import "../services/library_source_manager.dart";
import "../services/media_library.dart";
import "playlist_generator.dart";

/// Generates a playlist for the items at some locations, wherever they were
/// picked: each is matched against the library it belongs to.
class PlaylistGeneration {
  const PlaylistGeneration({
    required this.local,
    required this.libraryOf,
    required this.similarTo,
    this.others,
    this.playsOf,
    this.excluded,
    this.random,
  });

  /// The generation over [local], the [others] on this device and the
  /// libraries of [sources]. Podcasts and videos are nothing to match on.
  factory PlaylistGeneration.forSources(
    LibrarySourceManager sources, {
    required MediaLibrary local,
    Iterable<MediaLibrary> Function()? others,
    int Function(String location)? playsOf,
  }) => PlaylistGeneration(
    local: local,
    libraryOf: (location) async {
      for (final library in [local, ...?others?.call()]) {
        if (library.tagsOf(location) != null) return library;
      }
      return sources.libraryFor(location);
    },
    similarTo: sources.similarTo,
    others: others,
    playsOf: playsOf,
    excluded: (location) =>
        sources.isPodcast(location) ||
        sources.isVideo(location) ||
        MediaFiles.isVideo(location),
  );

  /// The local music, which a file outside every library is matched against.
  final MediaLibrary local;

  /// More libraries of music on this device, such as a phone's folders: a
  /// file outside every library is matched against these too.
  final Iterable<MediaLibrary> Function()? others;

  /// The library that has [location], loading its source when that is needed;
  /// null when no library has it.
  final Future<MediaLibrary?> Function(String location) libraryOf;

  /// The servers' own idea of what sounds like some tracks.
  final Future<List<String>> Function(List<String> seeds, {int limit})
  similarTo;

  final int Function(String location)? playsOf;

  /// Whether an item has nothing to match on, such as a podcast episode.
  final bool Function(String location)? excluded;

  final Random? random;

  /// The room a long selection leaves for matches.
  static const _matchesAtLeast = PlaylistGenerator.defaultLimit ~/ 2;

  /// The [paths] a playlist can be generated from: no radio streams, and
  /// nothing [excluded].
  List<String> seedsOf(Iterable<String> paths) => [
    for (final path in paths)
      if (!_isStream(path) && !(excluded?.call(path) ?? false)) path,
  ];

  /// The playlist for [paths]: them first, then what matches [criterion].
  /// [tagsOf] says what is known of an item that no library has.
  Future<List<String>> generate(
    List<String> paths,
    PlaylistCriterion criterion, {
    TrackTags? Function(String location)? tagsOf,
  }) async {
    final libraries = <MediaLibrary>{};
    final seeds = <TrackTags>[];
    for (final path in paths) {
      final library = await libraryOf(path);
      var tags = library?.tagsOf(path);
      if (library != null) libraries.add(library);
      if (tags == null) {
        tags = tagsOf?.call(path);
        if (library == null && !path.contains("://")) {
          libraries.addAll([local, ...?others?.call()]);
        }
      }
      // A server item nothing is known of can still be asked about.
      seeds.add(tags ?? TrackTags(path));
    }
    final candidates = {
      for (final library in libraries)
        for (final track in library.tracks) track.path: track,
    };
    final limit = max(
      PlaylistGenerator.defaultLimit,
      paths.length + _matchesAtLeast,
    );
    return ServerPlaylistBackend(
      similarTo,
      LocalPlaylistBackend(candidates.values, playsOf: playsOf, random: random),
    ).generate(seeds: seeds, criterion: criterion, limit: limit);
  }

  static bool _isStream(String path) =>
      path.startsWith("http://") || path.startsWith("https://");
}
