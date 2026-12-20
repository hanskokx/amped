import "dart:typed_data";

import "package:flutter_lame/flutter_lame.dart";

/// Turns 16-bit stereo PCM into MP3 frames.
abstract interface class Mp3Encoder {
  /// Encodes [left] and [right], each a channel of signed 16-bit samples.
  Future<Uint8List> encode(Int16List left, Int16List right);

  /// The frames still held when the audio ends.
  Future<Uint8List> flush();

  void close();
}

/// Makes the encoder for one track.
typedef Mp3EncoderFactory = Mp3Encoder Function();

/// Encodes with [LAME](https://lame.sourceforge.io), which `flutter_lame`
/// builds from source as a library of its own next to the app, in a worker
/// isolate.
class LameEncoder implements Mp3Encoder {
  LameEncoder({int sampleRate = 44100, int bitRate = 192})
    : _encoder = LameMp3Encoder(
        sampleRate: sampleRate,
        numChannels: 2,
        bitRate: bitRate,
      );

  final LameMp3Encoder _encoder;

  @override
  Future<Uint8List> encode(Int16List left, Int16List right) => _encoder.encode(
    leftChannel: left,
    rightChannel: right,
  );

  @override
  Future<Uint8List> flush() => _encoder.flush();

  @override
  void close() => _encoder.close();
}
