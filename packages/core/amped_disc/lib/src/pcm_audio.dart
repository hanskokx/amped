import "dart:typed_data";

/// The format of CD audio: 44.1 kHz, 16 bits, two channels.
const cdSampleRate = 44100;
const cdChannels = 2;
const cdBitsPerSample = 16;

/// How long the header of [cdWavHeader] is.
const cdWavHeaderBytes = 44;

/// The 44-byte header of a WAV file holding [dataLength] bytes of CD audio.
Uint8List cdWavHeader(int dataLength) {
  final bytes = ByteData(cdWavHeaderBytes);
  void tag(int at, String text) {
    for (var i = 0; i < 4; i++) {
      bytes.setUint8(at + i, text.codeUnitAt(i));
    }
  }

  const blockAlign = cdChannels * cdBitsPerSample ~/ 8;
  tag(0, "RIFF");
  bytes.setUint32(4, 36 + dataLength, Endian.little);
  tag(8, "WAVE");
  tag(12, "fmt ");
  bytes
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, cdChannels, Endian.little)
    ..setUint32(24, cdSampleRate, Endian.little)
    ..setUint32(28, cdSampleRate * blockAlign, Endian.little)
    ..setUint16(32, blockAlign, Endian.little)
    ..setUint16(34, cdBitsPerSample, Endian.little);
  tag(36, "data");
  bytes.setUint32(40, dataLength, Endian.little);
  return bytes.buffer.asUint8List();
}
