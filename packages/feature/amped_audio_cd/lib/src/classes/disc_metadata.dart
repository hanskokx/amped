import "package:meta/meta.dart";

/// What is known of one track of a disc.
@immutable
class DiscTrackInfo {
  const DiscTrackInfo({required this.number, this.title, this.artist});

  final int number;

  /// Null when nothing named the track.
  final String? title;

  /// Null when the track's artist is the album's.
  final String? artist;
}

/// Where the names of a disc came from.
enum DiscMetadataSource {
  /// MusicBrainz knew the disc.
  musicBrainz,

  /// The disc's own title, as the system reports it for the volume.
  volumeName,

  /// Nothing named the disc; tracks are numbered.
  none,
}

/// The album, artist and tracks of a disc.
@immutable
class DiscMetadata {
  const DiscMetadata({
    required this.source,
    this.album,
    this.artist,
    this.year,
    this.releaseId,
    this.tracks = const [],
  });

  final DiscMetadataSource source;
  final String? album;
  final String? artist;
  final int? year;

  /// The MusicBrainz release, which the cover art is found by.
  final String? releaseId;
  final List<DiscTrackInfo> tracks;

  /// What names track [number], or null.
  DiscTrackInfo? track(int number) {
    for (final track in tracks) {
      if (track.number == number) return track;
    }
    return null;
  }
}
