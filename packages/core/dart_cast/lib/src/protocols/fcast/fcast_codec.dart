/// Hand-written FlatBuffers codec for the FCast v4 `Message` union.
///
/// The reference schema is `fcast.fbs` (namespace `FCast.V4`). This codec
/// mirrors the generated Rust code by hand: a field declared at 0-based index
/// `i` lives at vtable byte offset `4 + 2 * i`, and a union occupies two
/// consecutive slots (the type byte, then the value offset). The
/// `flat_buffers` package has no union support, so union slots are written
/// explicitly.
///
/// The data model lives in `fcast_schema.dart`; the per-family pack/unpack
/// functions live in `fcast_codec_load.dart`, `fcast_codec_playback.dart` and
/// `fcast_codec_intro.dart`. This file holds the shared low-level helpers and
/// the top-level [packFcastMessage] / [unpackFcastMessage] entry points.
library;

import "dart:typed_data";

import "package:flat_buffers/flat_buffers.dart" as fb;

import "fcast_codec_intro.dart";
import "fcast_codec_load.dart";
import "fcast_codec_playback.dart";
import "fcast_schema.dart";

/// Reads the nested-table offset field at vtable byte offset [vt] of the
/// table at [tableOffset] and returns the absolute buffer offset of that
/// nested table, or null when the field is absent.
///
/// The hand-written codec has no generated `TableReader`s, so this exposes the
/// raw offset, which is then read with the scalar readers.
int? readFcastTableOffset(fb.BufferContext bc, int tableOffset, int vt) =>
    const _FcastTableOffsetReader().vTableGetNullable(bc, tableOffset, vt);

/// Reads a vector-of-tables field at vtable byte offset [vt] of the table at
/// [tableOffset] and returns the absolute buffer offsets of its element
/// tables, or null when the field is absent.
///
/// Used for `TracksAvailable.tracks`; each returned offset is then read with
/// the scalar readers.
List<int>? readFcastTableVector(
  fb.BufferContext bc,
  int tableOffset,
  int vt,
) => const fb.ListReader<int>(
  _FcastTableOffsetReader(),
  lazy: false,
).vTableGetNullable(bc, tableOffset, vt);

class _FcastTableOffsetReader extends fb.TableReader<int> {
  const _FcastTableOffsetReader();

  @override
  int createObject(fb.BufferContext bc, int offset) => offset;
}

/// Writes a `Time` struct (microseconds) at the current tail and returns its
/// offset, for use with `Builder.addStruct`.
int writeFcastTime(fb.Builder b, Duration time) {
  b.putUint64(time.inMicroseconds);
  return b.offset;
}

/// Reads the `Time` struct field at vtable byte offset [vt] of the table at
/// [tableOffset], or null when absent. `Time` is a single uint64, so the
/// scalar reader reads it directly.
Duration? readFcastTime(fb.BufferContext bc, int tableOffset, int vt) {
  final micros = const fb.Uint64Reader().vTableGetNullable(bc, tableOffset, vt);
  return micros == null ? null : Duration(microseconds: micros);
}

/// Serializes [message] as a complete FCast `Packet`: a root table whose
/// single `payload` union field carries the message type and its table.
Uint8List packFcastMessage(FcastMessage message) {
  final b = fb.Builder();
  final type = _fcastMessageTypeOf(message);
  final payload = _writeFcastPayload(b, message);
  b.startTable(2);
  b.addUint8(0, type.value);
  b.addOffset(1, payload);
  b.finish(b.endTable());
  return b.buffer;
}

/// Deserializes a complete FCast `Packet` produced by [packFcastMessage] or by
/// a reference receiver. Returns an [FcastUnknownMessage] for packet shapes
/// this codec does not model, so an unrecognized message never crashes a
/// session.
FcastMessage unpackFcastMessage(Uint8List bytes) {
  final bc = fb.BufferContext.fromBytes(bytes);
  final root = bc.derefObject(0);
  final typeValue = const fb.Uint8Reader().vTableGetNullable(bc, root, 4);
  final payload = readFcastTableOffset(bc, root, 6);
  final type = typeValue == null ? null : FcastMessageType.fromValue(typeValue);
  if (type == null || payload == null) {
    return FcastUnknownMessage(typeValue ?? 0);
  }
  return switch (type) {
    FcastMessageType.load =>
      readFcastLoad(bc, payload) ?? FcastUnknownMessage(type.value),
    FcastMessageType.progressChanged =>
      readFcastProgressChanged(bc, payload) ?? FcastUnknownMessage(type.value),
    FcastMessageType.volumeChanged =>
      readFcastVolumeChanged(bc, payload) ?? FcastUnknownMessage(type.value),
    FcastMessageType.playbackStateChanged =>
      readFcastPlaybackStateChanged(bc, payload) ??
          FcastUnknownMessage(type.value),
    FcastMessageType.speedChanged =>
      readFcastSpeedChanged(bc, payload) ?? FcastUnknownMessage(type.value),
    FcastMessageType.senderIntroduction =>
      readFcastSenderIntroduction(bc, payload) ??
          FcastUnknownMessage(type.value),
    FcastMessageType.receiverIntroduction =>
      readFcastReceiverIntroduction(bc, payload) ??
          FcastUnknownMessage(type.value),
    FcastMessageType.stopPlayback => readFcastStopPlayback(bc, payload),
    FcastMessageType.addSubtitleSource =>
      readFcastAddSubtitleSource(bc, payload) ??
          FcastUnknownMessage(type.value),
    FcastMessageType.setProgressUpdateInterval =>
      readFcastSetProgressUpdateInterval(bc, payload) ??
          FcastUnknownMessage(type.value),
    FcastMessageType.companionHelloRequest => readFcastCompanionHelloRequest(
      bc,
      payload,
    ),
    FcastMessageType.companionHelloResponse => readFcastCompanionHelloResponse(
      bc,
      payload,
    ),
    FcastMessageType.error => readFcastError(bc, payload),
    FcastMessageType.tracksAvailable =>
      readFcastTracksAvailable(bc, payload) ?? FcastUnknownMessage(type.value),
    FcastMessageType.changeTrack =>
      readFcastChangeTrack(bc, payload) ?? FcastUnknownMessage(type.value),
    _ => FcastUnknownMessage(type.value),
  };
}

FcastMessageType _fcastMessageTypeOf(FcastMessage message) => switch (message) {
  FcastLoadMessage() => FcastMessageType.load,
  FcastProgressChangedMessage() => FcastMessageType.progressChanged,
  FcastVolumeChangedMessage() => FcastMessageType.volumeChanged,
  FcastPlaybackStateChangedMessage() => FcastMessageType.playbackStateChanged,
  FcastSpeedChangedMessage() => FcastMessageType.speedChanged,
  FcastSenderIntroductionMessage() => FcastMessageType.senderIntroduction,
  FcastReceiverIntroductionMessage() => FcastMessageType.receiverIntroduction,
  FcastStopPlaybackMessage() => FcastMessageType.stopPlayback,
  FcastAddSubtitleSourceMessage() => FcastMessageType.addSubtitleSource,
  FcastSetProgressUpdateIntervalMessage() =>
    FcastMessageType.setProgressUpdateInterval,
  FcastCompanionHelloRequestMessage() => FcastMessageType.companionHelloRequest,
  FcastCompanionHelloResponseMessage() =>
    FcastMessageType.companionHelloResponse,
  FcastErrorMessage() => FcastMessageType.error,
  FcastTracksAvailableMessage() => FcastMessageType.tracksAvailable,
  FcastChangeTrackMessage() => FcastMessageType.changeTrack,
  FcastUnknownMessage() =>
    throw ArgumentError.value(
      message,
      "message",
      "an unknown message cannot be packed",
    ),
};

int _writeFcastPayload(fb.Builder b, FcastMessage message) => switch (message) {
  FcastLoadMessage() => writeFcastLoad(b, message),
  FcastProgressChangedMessage() => writeFcastProgressChanged(b, message),
  FcastVolumeChangedMessage() => writeFcastVolumeChanged(b, message),
  FcastPlaybackStateChangedMessage() => writeFcastPlaybackStateChanged(
    b,
    message,
  ),
  FcastSpeedChangedMessage() => writeFcastSpeedChanged(b, message),
  FcastSenderIntroductionMessage() => writeFcastSenderIntroduction(b, message),
  FcastReceiverIntroductionMessage() => writeFcastReceiverIntroduction(
    b,
    message,
  ),
  FcastStopPlaybackMessage() => writeFcastStopPlayback(b),
  FcastAddSubtitleSourceMessage() => writeFcastAddSubtitleSource(b, message),
  FcastSetProgressUpdateIntervalMessage() =>
    writeFcastSetProgressUpdateInterval(b, message),
  FcastCompanionHelloRequestMessage() => writeFcastCompanionHelloRequest(b),
  FcastCompanionHelloResponseMessage() => writeFcastCompanionHelloResponse(
    b,
    message,
  ),
  FcastErrorMessage() => writeFcastError(b, message),
  FcastTracksAvailableMessage() => writeFcastTracksAvailable(b, message),
  FcastChangeTrackMessage() => writeFcastChangeTrack(b, message),
  FcastUnknownMessage() =>
    throw ArgumentError.value(
      message,
      "message",
      "an unknown message cannot be packed",
    ),
};
