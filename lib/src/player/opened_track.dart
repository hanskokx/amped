/// How a track that has been opened is played.
enum TrackRoute {
  /// By the audio engine, from [OpenedTrack.location].
  audio,

  /// By the audio engine, which can't decode it: the video engine first decodes
  /// [OpenedTrack.location] to a file. That keeps the equalizer, the
  /// visualizations, the volume and seeking working as for any track.
  decodedAudio,

  /// By the video engine, sound and picture, from [OpenedTrack.videoLocation].
  video,

  /// By the video engine, from [OpenedTrack.videoLocation], with no picture:
  /// an audiobook, or a media server's AAC.
  videoSoundOnly,
}

/// Where a track is played from, once it has been found, and by what.
class OpenedTrack {
  /// A track that takes [route].
  const OpenedTrack({
    required this.location,
    required this.videoLocation,
    required this.route,
    required this.share,
  });

  /// What the audio engine opens, or the video engine decodes for it: a path,
  /// an address, or a media server's item, which the audio engine resolves.
  final String location;

  /// What the video engine opens to play it.
  final String videoLocation;

  /// What plays it.
  final TrackRoute route;

  /// The URL on the network share, for an item of a share's source, or null for
  /// anything else. It holds the login: it is never saved, and logged only
  /// through `Redaction.redact`.
  final String? share;
}

/// Why a track was not opened. The log says what went wrong already.
sealed class TrackOpenFailure {
  /// One of the reasons below.
  const TrackOpenFailure();
}

/// It is no longer to be played: another was chosen, or playback stopped.
class TrackSuperseded extends TrackOpenFailure {
  /// Leaves the track to whatever took its place.
  const TrackSuperseded();
}

/// The login it needs was not given: the user cancelled, or is asked later. The
/// next track may want the same login, so playback does not move on to it.
class TrackSignInDeclined extends TrackOpenFailure {
  /// Leaves playback where it is.
  const TrackSignInDeclined();
}

/// It can't be opened, and the next track may be.
class TrackCannotOpen extends TrackOpenFailure {
  /// Has playback move on.
  const TrackCannotOpen();
}
