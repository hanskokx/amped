/// FCast v4 message model: enums and the data classes the codec packs and
/// unpacks.
///
/// A hand-written mirror of the reference `fcast.fbs` (namespace
/// `FCast.V4`). Field order follows the schema's declaration order — a field
/// declared at index *i* lives at vtable slot `4 + 2 * i` — and union fields
/// occupy two consecutive slots (type byte, then value offset). See
/// `fcast_codec.dart` for the wire encoding.
library;

/// The `Message` union type ids (the payload's first field).
enum FcastMessageType {
  none(0),
  load(1),
  progressChanged(2),
  volumeChanged(3),
  playbackStateChanged(4),
  speedChanged(5),
  senderIntroduction(6),
  receiverIntroduction(7),
  stopPlayback(8),
  startMirroringSession(9),
  mirroringSessionDescription(10),
  queueInsert(11),
  queueRemove(12),
  tracksAvailable(13),
  changeTrack(14),
  queueItemSelected(15),
  addSubtitleSource(16),
  setProgressUpdateInterval(17),
  companionHelloRequest(18),
  companionHelloResponse(19),
  companionResourceInfoRequest(20),
  companionResourceInfoResponse(21),
  companionResourceRequest(22),
  error(23);

  const FcastMessageType(this.value);

  /// The wire value of this union type.
  final int value;

  /// The type with the given wire [value], or null when unknown.
  static FcastMessageType? fromValue(int value) {
    for (final type in values) {
      if (type.value == value) return type;
    }
    return null;
  }
}

/// The `PlaybackState` enum.
enum FcastPlaybackState {
  idle(0),
  buffering(1),
  playing(2),
  paused(3),
  ended(4);

  const FcastPlaybackState(this.value);

  /// The wire value of this state.
  final int value;

  /// The state with the given wire [value], or null when unknown.
  static FcastPlaybackState? fromValue(int value) {
    for (final state in values) {
      if (state.value == value) return state;
    }
    return null;
  }
}

/// The `ErrorKind` enum.
enum FcastErrorKind {
  invalidOpcode(0),
  resourceNotFound(1),
  seekOutOfRange(2),
  volumeOutOfRange(3),
  rateOutOfRange(4),
  unsupportedFormat(5),
  malformedBody(6),
  invalidState(7),
  queuePositionOutOfRange(8),
  queueRemovePlayingItem(9),
  queueFull(10),
  invalidPayloadType(11),
  internal(12);

  const FcastErrorKind(this.value);

  /// The wire value of this error kind.
  final int value;

  /// The kind with the given wire [value], or null when unknown.
  static FcastErrorKind? fromValue(int value) {
    for (final kind in values) {
      if (kind.value == value) return kind;
    }
    return null;
  }
}

/// The `DeviceInfo` table: who is introducing itself.
class FcastDeviceInfo {
  const FcastDeviceInfo({this.displayName, this.appName, this.appVersion});

  /// The user-facing name of the device.
  final String? displayName;

  /// The application name.
  final String? appName;

  /// The application version.
  final String? appVersion;
}

/// The `MediaItem` table: one playable item (a single source).
class FcastMediaItem {
  const FcastMediaItem({
    required this.container,
    required this.sourceUrl,
    this.startTime,
    this.volume,
    this.speed,
    this.title,
    this.thumbnailUrl,
  });

  /// The MIME type of the container, e.g. `video/mp4` or `audio/mpeg`.
  final String container;

  /// URL the receiver fetches the media from (the local media proxy).
  final String sourceUrl;

  /// Optional playback start offset.
  final Duration? startTime;

  /// Optional initial volume, 0.0-1.0.
  final double? volume;

  /// Optional initial playback speed.
  final double? speed;

  /// Optional title.
  final String? title;

  /// Optional thumbnail/artwork URL.
  final String? thumbnailUrl;
}

/// Base class for every `Message` union member.
///
/// Sealed so the codec's pack-side switches over [FcastMessage] are checked
/// for exhaustiveness — a new union member cannot be added without the codec
/// learning to pack and unpack it.
sealed class FcastMessage {
  const FcastMessage();
}

/// `Load`: play the given media item.
class FcastLoadMessage extends FcastMessage {
  const FcastLoadMessage(this.mediaItem);

  /// The media to load (a `MediaSource.Single`).
  final FcastMediaItem mediaItem;
}

/// `ProgressChanged`: a seek (sender to receiver) or a progress push
/// (receiver to sender).
class FcastProgressChangedMessage extends FcastMessage {
  const FcastProgressChangedMessage({this.position, this.duration});

  /// New playback position, when set.
  final Duration? position;

  /// Media duration, when set.
  final Duration? duration;
}

/// `VolumeChanged`: set the receiver volume, 0.0-1.0.
class FcastVolumeChangedMessage extends FcastMessage {
  const FcastVolumeChangedMessage(this.volume);

  /// The new volume.
  final double volume;
}

/// `PlaybackStateChanged`: the playback state.
class FcastPlaybackStateChangedMessage extends FcastMessage {
  const FcastPlaybackStateChangedMessage(this.state);

  /// The new state.
  final FcastPlaybackState state;
}

/// `SpeedChanged`: set the playback speed.
class FcastSpeedChangedMessage extends FcastMessage {
  const FcastSpeedChangedMessage(this.speed);

  /// The new speed (1.0 = normal).
  final double speed;
}

/// `SenderIntroduction`: the sender identifies itself.
class FcastSenderIntroductionMessage extends FcastMessage {
  const FcastSenderIntroductionMessage(this.deviceInfo);

  /// The sender's device info.
  final FcastDeviceInfo deviceInfo;
}

/// `ReceiverIntroduction`: the receiver identifies itself.
class FcastReceiverIntroductionMessage extends FcastMessage {
  const FcastReceiverIntroductionMessage(this.deviceInfo);

  /// The receiver's device info.
  final FcastDeviceInfo deviceInfo;
}

/// `StopPlayback`: stop the current media.
class FcastStopPlaybackMessage extends FcastMessage {
  const FcastStopPlaybackMessage();
}

/// `AddSubtitleSource`: offer a subtitle track to the receiver.
class FcastAddSubtitleSourceMessage extends FcastMessage {
  const FcastAddSubtitleSourceMessage({
    required this.url,
    this.select,
    this.name,
  });

  /// URL of the subtitle file.
  final String url;

  /// Whether to select the track immediately.
  final bool? select;

  /// Human-readable track name.
  final String? name;
}

/// `SetProgressUpdateInterval`: ask the receiver to push progress at this
/// interval (at least 100ms).
class FcastSetProgressUpdateIntervalMessage extends FcastMessage {
  const FcastSetProgressUpdateIntervalMessage(this.interval);

  /// The progress update interval.
  final Duration interval;
}

/// `CompanionHelloRequest`: begin companion-resource negotiation. Sent so
/// the receiver knows the sender supports companions; this implementation
/// does not use companion resources.
class FcastCompanionHelloRequestMessage extends FcastMessage {
  const FcastCompanionHelloRequestMessage();
}

/// `CompanionHelloResponse`: the receiver's companion provider id.
class FcastCompanionHelloResponseMessage extends FcastMessage {
  const FcastCompanionHelloResponseMessage({this.providerId});

  /// The receiver's companion provider id.
  final int? providerId;
}

/// `Error`: the receiver reported a problem.
class FcastErrorMessage extends FcastMessage {
  const FcastErrorMessage({required this.kind, this.packetNum});

  /// The error kind.
  final FcastErrorKind? kind;

  /// The packet sequence number that caused the error, when known.
  final int? packetNum;
}

/// The `MediaTrackType` enum.
enum FcastTrackType {
  video(0),
  audio(1),
  subtitle(2);

  const FcastTrackType(this.value);

  /// The wire value of this track type.
  final int value;

  /// The track type with the given wire [value], or null when unknown.
  static FcastTrackType? fromValue(int value) {
    for (final type in values) {
      if (type.value == value) return type;
    }
    return null;
  }
}

/// The `MediaTrack` table: one track in the receiver's catalog.
class FcastMediaTrack {
  const FcastMediaTrack({required this.iso639, this.id, this.title});

  /// The receiver-assigned catalog id, used by `ChangeTrack` to select it.
  final int? id;

  /// An ISO 639 language code, or `und` when no language applies.
  final String iso639;

  /// Human-readable track title.
  final String? title;
}

/// `TracksAvailable`: the receiver's current track catalog, pushed after a
/// load and whenever tracks change. External subtitles are advertised after
/// the embedded tracks, in catalog order.
class FcastTracksAvailableMessage extends FcastMessage {
  const FcastTracksAvailableMessage(this.tracks);

  /// The available tracks, in catalog order.
  final List<FcastMediaTrack> tracks;
}

/// `ChangeTrack`: select a track, or disable rendering of [trackType] when
/// [trackId] is null.
class FcastChangeTrackMessage extends FcastMessage {
  const FcastChangeTrackMessage({required this.trackType, this.trackId});

  /// The catalog id of the track to select, or null to disable the track
  /// type's rendering.
  final int? trackId;

  /// The kind of track to change.
  final FcastTrackType trackType;
}

/// A message the codec does not model, so unknown types do not crash the
/// session.
class FcastUnknownMessage extends FcastMessage {
  const FcastUnknownMessage(this.type);

  /// The raw union type id.
  final int type;
}
