/// Codec for the playback-control and error messages.
///
/// Covers `ProgressChanged`, `VolumeChanged`, `PlaybackStateChanged`,
/// `SpeedChanged`, `StopPlayback`, `AddSubtitleSource`,
/// `SetProgressUpdateInterval` and `Error`. Field slots follow `fcast.fbs`;
/// all enums here are `ubyte`, so they travel as single bytes.
library;

import "package:flat_buffers/flat_buffers.dart" as fb;

import "fcast_codec.dart";
import "fcast_schema.dart";

/// Writes a `ProgressChanged` message and returns its offset. Both fields are
/// optional `Time` structs.
int writeFcastProgressChanged(
  fb.Builder b,
  FcastProgressChangedMessage message,
) {
  b.startTable(2);
  if (message.position != null) {
    b.addStruct(0, writeFcastTime(b, message.position!));
  }
  if (message.duration != null) {
    b.addStruct(1, writeFcastTime(b, message.duration!));
  }
  return b.endTable();
}

/// Reads a `ProgressChanged` message at [offset], or null when it carries
/// neither a position nor a duration.
FcastProgressChangedMessage? readFcastProgressChanged(
  fb.BufferContext bc,
  int offset,
) {
  // position is field 0 (vtable byte 4), duration field 1 (byte 6).
  final position = readFcastTime(bc, offset, 4);
  final duration = readFcastTime(bc, offset, 6);
  if (position == null && duration == null) {
    return null;
  }
  return FcastProgressChangedMessage(position: position, duration: duration);
}

/// Writes a `VolumeChanged` message and returns its offset.
int writeFcastVolumeChanged(fb.Builder b, FcastVolumeChangedMessage message) {
  b.startTable(1);
  b.addFloat32(0, message.volume);
  return b.endTable();
}

/// Reads a `VolumeChanged` message at [offset], or null when no volume is
/// present.
FcastVolumeChangedMessage? readFcastVolumeChanged(
  fb.BufferContext bc,
  int offset,
) {
  final volume = const fb.Float32Reader().vTableGetNullable(bc, offset, 4);
  return volume == null ? null : FcastVolumeChangedMessage(volume);
}

/// Writes a `PlaybackStateChanged` message and returns its offset.
int writeFcastPlaybackStateChanged(
  fb.Builder b,
  FcastPlaybackStateChangedMessage message,
) {
  b.startTable(1);
  b.addUint8(0, message.state.value);
  return b.endTable();
}

/// Reads a `PlaybackStateChanged` message at [offset], or null when the state
/// byte is absent or unknown.
FcastPlaybackStateChangedMessage? readFcastPlaybackStateChanged(
  fb.BufferContext bc,
  int offset,
) {
  final value = const fb.Uint8Reader().vTableGetNullable(bc, offset, 4);
  final state = value == null ? null : FcastPlaybackState.fromValue(value);
  return state == null ? null : FcastPlaybackStateChangedMessage(state);
}

/// Writes a `SpeedChanged` message and returns its offset.
int writeFcastSpeedChanged(fb.Builder b, FcastSpeedChangedMessage message) {
  b.startTable(1);
  b.addFloat32(0, message.speed);
  return b.endTable();
}

/// Reads a `SpeedChanged` message at [offset], or null when no speed is
/// present.
FcastSpeedChangedMessage? readFcastSpeedChanged(
  fb.BufferContext bc,
  int offset,
) {
  final speed = const fb.Float32Reader().vTableGetNullable(bc, offset, 4);
  return speed == null ? null : FcastSpeedChangedMessage(speed);
}

/// Writes an empty `StopPlayback` table and returns its offset.
int writeFcastStopPlayback(fb.Builder b) {
  b.startTable(0);
  return b.endTable();
}

/// Reads a `StopPlayback` message at [offset]. The table is empty, so this
/// always returns a message.
FcastStopPlaybackMessage readFcastStopPlayback(
  fb.BufferContext bc,
  int offset,
) => const FcastStopPlaybackMessage();

/// Writes an `AddSubtitleSource` message and returns its offset. The optional
/// `metadata` table (slot 3) is not modeled.
int writeFcastAddSubtitleSource(
  fb.Builder b,
  FcastAddSubtitleSourceMessage message,
) {
  final url = b.writeString(message.url);
  final name = message.name == null ? null : b.writeString(message.name!);
  b.startTable(4);
  b.addOffset(0, url);
  b.addBool(1, message.select);
  if (name != null) {
    b.addOffset(2, name);
  }
  return b.endTable();
}

/// Reads an `AddSubtitleSource` message at [offset], or null when the required
/// `url` is missing.
FcastAddSubtitleSourceMessage? readFcastAddSubtitleSource(
  fb.BufferContext bc,
  int offset,
) {
  final url = const fb.StringReader().vTableGetNullable(bc, offset, 4);
  if (url == null) {
    return null;
  }
  return FcastAddSubtitleSourceMessage(
    url: url,
    select: const fb.BoolReader().vTableGetNullable(bc, offset, 6),
    name: const fb.StringReader().vTableGetNullable(bc, offset, 8),
  );
}

/// Writes a `SetProgressUpdateInterval` message and returns its offset. The
/// interval is a `Time` struct (microseconds).
int writeFcastSetProgressUpdateInterval(
  fb.Builder b,
  FcastSetProgressUpdateIntervalMessage message,
) {
  b.startTable(1);
  b.addStruct(0, writeFcastTime(b, message.interval));
  return b.endTable();
}

/// Reads a `SetProgressUpdateInterval` message at [offset], or null when no
/// interval is present.
FcastSetProgressUpdateIntervalMessage? readFcastSetProgressUpdateInterval(
  fb.BufferContext bc,
  int offset,
) {
  final interval = readFcastTime(bc, offset, 4);
  return interval == null
      ? null
      : FcastSetProgressUpdateIntervalMessage(interval);
}

/// Writes an `Error` message and returns its offset.
int writeFcastError(fb.Builder b, FcastErrorMessage message) {
  b.startTable(2);
  b.addUint8(0, message.kind?.value);
  b.addUint32(1, message.packetNum);
  return b.endTable();
}

/// Reads an `Error` message at [offset]. The kind is optional, so this always
/// returns a message.
FcastErrorMessage readFcastError(fb.BufferContext bc, int offset) {
  final value = const fb.Uint8Reader().vTableGetNullable(bc, offset, 4);
  return FcastErrorMessage(
    kind: value == null ? null : FcastErrorKind.fromValue(value),
    packetNum: const fb.Uint32Reader().vTableGetNullable(bc, offset, 6),
  );
}

/// Writes a `TracksAvailable` message and returns its offset. The `MediaTrack`
/// `metadata` union (slots 3 and 4) is not modeled, so those slots stay
/// absent; a receiver that fills them is still read correctly.
int writeFcastTracksAvailable(
  fb.Builder b,
  FcastTracksAvailableMessage message,
) {
  // Every track table (and the strings it references) is written before the
  // vector, because writeList asserts it is not inside a vtable.
  final trackOffsets = <int>[];
  for (final track in message.tracks) {
    trackOffsets.add(_writeFcastMediaTrack(b, track));
  }
  final tracks = b.writeList(trackOffsets);
  b.startTable(1);
  b.addOffset(0, tracks);
  return b.endTable();
}

/// Reads a `TracksAvailable` message at [offset], or null when the tracks
/// vector is absent.
FcastTracksAvailableMessage? readFcastTracksAvailable(
  fb.BufferContext bc,
  int offset,
) {
  final trackOffsets = readFcastTableVector(bc, offset, 4);
  if (trackOffsets == null) {
    return null;
  }
  final tracks = <FcastMediaTrack>[];
  for (final trackOffset in trackOffsets) {
    final track = _readFcastMediaTrack(bc, trackOffset);
    if (track != null) {
      tracks.add(track);
    }
  }
  return FcastTracksAvailableMessage(tracks);
}

/// Writes a `MediaTrack` table and returns its offset. Slots: id(0),
/// iso_639(1, required), title(2), metadata union(3, 4).
int _writeFcastMediaTrack(fb.Builder b, FcastMediaTrack track) {
  final iso639 = b.writeString(track.iso639);
  final title = track.title == null ? null : b.writeString(track.title!);
  b.startTable(5);
  b.addUint32(0, track.id);
  b.addOffset(1, iso639);
  if (title != null) {
    b.addOffset(2, title);
  }
  return b.endTable();
}

/// Reads a `MediaTrack` table at [offset], or null when the required
/// `iso_639` is missing. The `metadata` union is not modeled.
FcastMediaTrack? _readFcastMediaTrack(fb.BufferContext bc, int offset) {
  final iso639 = const fb.StringReader().vTableGetNullable(bc, offset, 6);
  if (iso639 == null) {
    return null;
  }
  return FcastMediaTrack(
    id: const fb.Uint32Reader().vTableGetNullable(bc, offset, 4),
    iso639: iso639,
    title: const fb.StringReader().vTableGetNullable(bc, offset, 8),
  );
}

/// Writes a `ChangeTrack` message and returns its offset. Slots: id(0,
/// optional uint32), track_type(1, ubyte).
int writeFcastChangeTrack(fb.Builder b, FcastChangeTrackMessage message) {
  b.startTable(2);
  if (message.trackId != null) {
    b.addUint32(0, message.trackId!);
  }
  b.addUint8(1, message.trackType.value);
  return b.endTable();
}

/// Reads a `ChangeTrack` message at [offset], or null when the required
/// `track_type` is missing or unknown.
FcastChangeTrackMessage? readFcastChangeTrack(
  fb.BufferContext bc,
  int offset,
) {
  final typeValue = const fb.Uint8Reader().vTableGetNullable(bc, offset, 6);
  final trackType =
      typeValue == null ? null : FcastTrackType.fromValue(typeValue);
  if (trackType == null) {
    return null;
  }
  return FcastChangeTrackMessage(
    trackId: const fb.Uint32Reader().vTableGetNullable(bc, offset, 4),
    trackType: trackType,
  );
}
