import "dart:isolate";
import "dart:typed_data";

import "package:amped_lame/amped_lame.dart";

import "../settings/rip_settings.dart";
import "lossless_encoders.dart";

/// Turns 16-bit stereo PCM into the frames of an audio file.
abstract interface class PcmEncoder {
  /// Encodes [left] and [right], each a channel of signed 16-bit samples.
  Future<Uint8List> encode(Int16List left, Int16List right);

  /// The frames still held when the audio ends.
  Future<Uint8List> flush();

  /// What goes over the first bytes of the finished file so players know its
  /// length (an MP3's Xing frame, a WAV header, FLAC's STREAMINFO); empty
  /// when there is none. Asked for after [flush].
  Future<Uint8List> header();

  void close();
}

/// Makes the encoder for one track in [format]; [quality] is for an MP3 only.
typedef EncoderFactory = PcmEncoder Function(
  RipFormat format,
  Mp3Quality quality,
);

/// The encoders Amped has: LAME for MP3, and the lossless ones in Dart.
PcmEncoder encoderFor(RipFormat format, Mp3Quality quality) => switch (format) {
  RipFormat.mp3 => LameMp3Encoder(quality),
  RipFormat.flac => FlacEncoder(),
  RipFormat.wav => WavEncoder(),
};

/// Encodes with [LAME](https://lame.sourceforge.io) (`amped_lame`), a call at
/// a time in an isolate, so the window keeps drawing while a disc is ripped.
class LameMp3Encoder implements PcmEncoder {
  LameMp3Encoder(Mp3Quality quality)
    : _encoder = LameEncoder.open(
        vbr: quality.vbr,
        bitrate: quality.bitrate,
        quality: quality.vbrQuality,
      );

  final LameEncoder _encoder;

  @override
  Future<Uint8List> encode(Int16List left, Int16List right) {
    final address = _encoder.address;
    return Isolate.run(
      () => LameEncoder.fromAddress(address).encode(left, right),
    );
  }

  @override
  Future<Uint8List> flush() {
    final address = _encoder.address;
    return Isolate.run(() => LameEncoder.fromAddress(address).flush());
  }

  @override
  Future<Uint8List> header() {
    final address = _encoder.address;
    return Isolate.run(() => LameEncoder.fromAddress(address).tag());
  }

  @override
  void close() => _encoder.close();
}
