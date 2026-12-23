import "dart:io";
import "dart:typed_data";

/// The sample rate (Hz), length and average bitrate (kbps) of the FLAC file
/// at [path], from its STREAMINFO block; `null` when it isn't FLAC or can't
/// be read. The bitrate is the file size over the length, as the classic player shows
/// it for FLAC.
({int sampleRate, Duration? duration, int? bitrate})? readFlacStreamInfo(
  String path,
) {
  final Uint8List head;
  final int size;
  try {
    final file = File(path).openSync();
    try {
      size = file.lengthSync();
      var start = 0;
      final id3 = file.readSync(10);
      // Some encoders put an ID3v2 tag before the FLAC stream.
      if (id3.length == 10 &&
          id3[0] == 0x49 &&
          id3[1] == 0x44 &&
          id3[2] == 0x33) {
        start =
            10 +
            ((id3[6] & 0x7f) << 21 |
                (id3[7] & 0x7f) << 14 |
                (id3[8] & 0x7f) << 7 |
                (id3[9] & 0x7f));
      }
      file.setPositionSync(start);
      head = file.readSync(8 + 34);
    } finally {
      file.closeSync();
    }
  } on Object {
    return null;
  }
  // "fLaC", then the STREAMINFO block (type 0, always first).
  if (head.length < 8 + 34 ||
      String.fromCharCodes(head.sublist(0, 4)) != "fLaC" ||
      head[4] & 0x7f != 0) {
    return null;
  }
  // After the block and frame sizes: 20 bits of sample rate, 3 of channels,
  // 5 of bits per sample and 36 of total samples.
  final sampleRate = head[18] << 12 | head[19] << 4 | head[20] >> 4;
  if (sampleRate == 0) return null;
  final samples =
      (head[21] & 0x0f) * 0x100000000 +
      (head[22] << 24 | head[23] << 16 | head[24] << 8 | head[25]);
  if (samples == 0) {
    return (sampleRate: sampleRate, duration: null, bitrate: null);
  }
  final seconds = samples / sampleRate;
  return (
    sampleRate: sampleRate,
    duration: Duration(microseconds: (seconds * 1e6).round()),
    bitrate: (size * 8 / seconds / 1000).round(),
  );
}

/// The channel count in the header of the audio file at [path] (WAV,
/// FLAC, MP3, Ogg Vorbis or Opus), or `null` when it can't be told.
int? readChannelCount(String path) {
  final Uint8List head;
  try {
    final file = File(path).openSync();
    try {
      head = file.readSync(64 * 1024);
    } finally {
      file.closeSync();
    }
  } on Object {
    return null;
  }
  bool at(int offset, String text) {
    if (offset + text.length > head.length) return false;
    for (var i = 0; i < text.length; i++) {
      if (head[offset + i] != text.codeUnitAt(i)) return false;
    }
    return true;
  }

  int u32le(int o) =>
      head[o] | head[o + 1] << 8 | head[o + 2] << 16 | head[o + 3] << 24;

  // MP4 (AAC): its sound data can look like MP3 frames, so it is not read.
  if (at(4, "ftyp")) return null;
  // WAV: the `fmt ` chunk's channel count.
  if (at(0, "RIFF") && at(8, "WAVE")) {
    var o = 12;
    while (o + 8 <= head.length) {
      final size = u32le(o + 4);
      if (at(o, "fmt ") && o + 12 <= head.length) {
        return head[o + 10] | head[o + 11] << 8;
      }
      o += 8 + size + (size & 1);
    }
    return null;
  }
  // FLAC: STREAMINFO, 3 bits after the 20-bit sample rate.
  if (at(0, "fLaC") && head.length >= 8 + 13) {
    return ((head[8 + 12] >> 1) & 7) + 1;
  }
  // Ogg: the Vorbis or Opus identification header in the first page.
  if (at(0, "OggS")) {
    for (var o = 0; o + 16 < head.length && o < 512; o++) {
      if (at(o, "\u0001vorbis")) return head[o + 11];
      if (at(o, "OpusHead")) return head[o + 9];
    }
    return null;
  }
  // MP3: the first frame header after any ID3v2 tag; channel mode 3 is
  // mono.
  var o = 0;
  if (at(0, "ID3") && head.length >= 10) {
    o =
        10 +
        ((head[6] & 0x7f) << 21 |
            (head[7] & 0x7f) << 14 |
            (head[8] & 0x7f) << 7 |
            (head[9] & 0x7f));
    if (o >= head.length) {
      // A large tag (cover art): read on from its end.
      try {
        final file = File(path).openSync()..setPositionSync(o);
        final frames = file.readSync(8 * 1024);
        file.closeSync();
        return _mp3Channels(frames, 0);
      } on Object {
        return null;
      }
    }
  }
  return _mp3Channels(head, o);
}

int? _mp3Channels(Uint8List bytes, int start) {
  for (var o = start; o + 4 <= bytes.length; o++) {
    // Frame sync, a valid version/layer, bitrate and sample rate.
    if (bytes[o] == 0xff &&
        bytes[o + 1] & 0xe0 == 0xe0 &&
        bytes[o + 1] & 0x18 != 0x08 &&
        bytes[o + 1] & 0x06 != 0 &&
        bytes[o + 2] & 0xf0 != 0xf0 &&
        bytes[o + 2] & 0x0c != 0x0c) {
      return (bytes[o + 3] >> 6) == 3 ? 1 : 2;
    }
  }
  return null;
}
