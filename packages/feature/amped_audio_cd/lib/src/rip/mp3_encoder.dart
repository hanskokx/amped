import "dart:isolate";
import "dart:typed_data";

import "package:amped_lame/amped_lame.dart";

import "../settings/rip_settings.dart";

/// Turns 16-bit stereo PCM into MP3 frames.
abstract interface class Mp3Encoder {
  /// Encodes [left] and [right], each a channel of signed 16-bit samples.
  Future<Uint8List> encode(Int16List left, Int16List right);

  /// The frames still held when the audio ends.
  Future<Uint8List> flush();

  /// The frame that goes over the first bytes of the finished file so players
  /// know its length; empty when there is none. Asked for after [flush].
  Future<Uint8List> header();

  void close();
}

/// Makes the encoder for one track at [quality].
typedef Mp3EncoderFactory = Mp3Encoder Function(Mp3Quality quality);

/// Encodes with [LAME](https://lame.sourceforge.io) (`amped_lame`), a call at
/// a time in an isolate, so the window keeps drawing while a disc is ripped.
class LameMp3Encoder implements Mp3Encoder {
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
