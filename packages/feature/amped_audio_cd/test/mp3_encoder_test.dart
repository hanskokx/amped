import "dart:typed_data";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("the encoders are the ones for each format", () {
    const quality = Mp3Quality(vbr: false, bitrate: 128, vbrQuality: 4);
    expect(encoderFor(RipFormat.flac, quality), isA<FlacEncoder>());
    expect(encoderFor(RipFormat.wav, quality), isA<WavEncoder>());
  });

  test("LAME turns samples into MP3 frames, in an isolate", () async {
    const quality = Mp3Quality(vbr: false, bitrate: 128, vbrQuality: 4);
    final encoder = encoderFor(RipFormat.mp3, quality);
    addTearDown(encoder.close);
    final silence = Int16List(44100);

    final frames = await encoder.encode(silence, silence);
    final rest = await encoder.flush();
    final header = await encoder.header();

    expect(frames.length + rest.length, greaterThan(0));
    expect(header, isNotEmpty);
  });
}
