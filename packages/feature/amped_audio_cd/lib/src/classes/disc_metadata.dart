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

  Map<String, Object?> toJson() => {
    "number": number,
    if (title != null) "title": title,
    if (artist != null) "artist": artist,
  };

  factory DiscTrackInfo.fromJson(Map<String, Object?> json) => DiscTrackInfo(
    number: json["number"]! as int,
    title: json["title"] as String?,
    artist: json["artist"] as String?,
  );
}

/// Where the names of a disc came from.
enum DiscMetadataSource {
  /// MusicBrainz knew the disc.
  musicBrainz,

  /// What the disc says of itself (CD-TEXT): album, artist and track names.
  cdText,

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

  Map<String, Object?> toJson() => {
    "source": source.name,
    if (album != null) "album": album,
    if (artist != null) "artist": artist,
    if (year != null) "year": year,
    if (releaseId != null) "releaseId": releaseId,
    "tracks": [for (final track in tracks) track.toJson()],
  };

  /// Reads what [toJson] wrote; a source this version doesn't know is read
  /// as none.
  factory DiscMetadata.fromJson(Map<String, Object?> json) => DiscMetadata(
    source: DiscMetadataSource.values.firstWhere(
      (source) => source.name == json["source"],
      orElse: () => DiscMetadataSource.none,
    ),
    album: json["album"] as String?,
    artist: json["artist"] as String?,
    year: json["year"] as int?,
    releaseId: json["releaseId"] as String?,
    tracks: [
      for (final track in (json["tracks"] as List<Object?>? ?? const []))
        DiscTrackInfo.fromJson(track! as Map<String, Object?>),
    ],
  );
}
