import "dart:io";

import "package:flutter/foundation.dart";

import "aiff_track.dart";
import "inserted_disc.dart";
import "linux_cd.dart";
import "windows_cd.dart";

/// The audio of one track: [dataLength] bytes of CD audio (16-bit stereo at
/// 44.1 kHz, little-endian PCM).
abstract interface class TrackPcm {
  int get dataLength;

  /// The samples in order. Fails with a [DiscReadException] where the disc
  /// cannot be read.
  Stream<Uint8List> readPcm();
}

/// Opens the tracks of an audio disc.
abstract interface class DiscAudioReader {
  /// The reader of this platform, or null where Amped does not read discs.
  static DiscAudioReader? forPlatform() {
    if (kIsWeb) return null;
    return switch (defaultTargetPlatform) {
      TargetPlatform.macOS => const MacDiscAudioReader(),
      TargetPlatform.linux => const LinuxDiscAudioReader(),
      TargetPlatform.windows => const WindowsDiscAudioReader(),
      _ => null,
    };
  }

  /// Track [number] of [disc]. Throws a [DiscReadException] when the track
  /// is not there or cannot be read.
  Future<TrackPcm> open(InsertedDisc disc, int number);
}

/// Reads the AIFF files macOS shows an audio CD's tracks as.
class MacDiscAudioReader implements DiscAudioReader {
  const MacDiscAudioReader();

  @override
  Future<TrackPcm> open(InsertedDisc disc, int number) async {
    final file = await macTrackFile(disc.mountPath, number);
    if (file == null) {
      throw DiscReadException("Track $number is not on the disc");
    }
    return AiffTrack.open(File(file.path));
  }
}
