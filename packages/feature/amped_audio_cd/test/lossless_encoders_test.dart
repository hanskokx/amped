import "dart:io";
import "dart:math";
import "dart:typed_data";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:flutter_test/flutter_test.dart";

/// A second and a bit of stereo: a tone, noise, a silent stretch, and a block
/// of full-scale square wave to push the predictors.
(Int16List, Int16List) _signal() {
  final random = Random(7);
  const length = 44100 + 1234;
  final left = Int16List(length);
  final right = Int16List(length);
  for (var i = 0; i < length; i++) {
    left[i] = (sin(i * 0.05) * 12000 + random.nextInt(200) - 100).round();
    right[i] = (sin(i * 0.031) * 9000).round();
    if (i > 20000 && i < 25000) {
      left[i] = 0;
      right[i] = 0;
    }
    if (i > 30000 && i < 31000) {
      left[i] = i.isEven ? 32767 : -32768;
      right[i] = i.isEven ? -32768 : 32767;
    }
  }
  return (left, right);
}

/// Feeds the signal in uneven pieces, as a drive does, and gives the file.
Future<Uint8List> _encode(PcmEncoder encoder, Int16List l, Int16List r) async {
  final out = BytesBuilder();
  for (var at = 0; at < l.length;) {
    final end = min(l.length, at + 1000 + (at % 7) * 311);
    out.add(
      await encoder.encode(
        Int16List.sublistView(l, at, end),
        Int16List.sublistView(r, at, end),
      ),
    );
    at = end;
  }
  out.add(await encoder.flush());
  final bytes = out.takeBytes();
  final header = await encoder.header();
  bytes.setRange(0, header.length, header);
  return bytes;
}

void main() {
  final (left, right) = _signal();

  test("a WAV file is a RIFF header and the samples as they are", () async {
    final bytes = await _encode(WavEncoder(), left, right);
    final data = ByteData.sublistView(bytes);
    expect(String.fromCharCodes(bytes.sublist(0, 4)), "RIFF");
    expect(String.fromCharCodes(bytes.sublist(8, 12)), "WAVE");
    expect(data.getUint32(40, Endian.little), left.length * 4);
    expect(data.getUint32(4, Endian.little), 36 + left.length * 4);
    expect(bytes.length, 44 + left.length * 4);
    expect(data.getInt16(44, Endian.little), left[0]);
    expect(data.getInt16(46, Endian.little), right[0]);
    final last = bytes.length - 4;
    expect(data.getInt16(last, Endian.little), left.last);
  });

  test("a WAV file of no audio is a header", () async {
    final bytes = await _encode(WavEncoder(), Int16List(0), Int16List(0));
    expect(bytes.length, 44);
  });

  group("FLAC", () {
    test(
      "is smaller than the samples, with a STREAMINFO that says how many",
      () async {
        final bytes = await _encode(FlacEncoder(), left, right);
        expect(String.fromCharCodes(bytes.sublist(0, 4)), "fLaC");
        expect(bytes.length, lessThan(left.length * 4));
        // 36 bits of samples sit at the end of byte 21 (bits 148..183).
        final data = ByteData.sublistView(bytes);
        final samples = ((data.getUint8(21) & 0x0f) << 32) | data.getUint32(22);
        expect(samples, left.length);
      },
    );

    test("decodes to the samples that went in", () async {
      final flac = await Process.run("which", ["flac"]);
      if (flac.exitCode != 0) {
        markTestSkipped("the flac tool is not installed");
        return;
      }
      final dir = Directory.systemTemp.createTempSync("flac_test");
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File("${dir.path}/a.flac")
        ..writeAsBytesSync(await _encode(FlacEncoder(), left, right));
      final out = "${dir.path}/a.raw";
      final result = await Process.run("flac", [
        "-d",
        "-f",
        "--force-raw-format",
        "--endian=little",
        "--sign=signed",
        "-o",
        out,
        file.path,
      ]);
      expect(result.exitCode, 0, reason: "${result.stderr}");
      final raw = ByteData.sublistView(File(out).readAsBytesSync());
      expect(raw.lengthInBytes, left.length * 4);
      for (var i = 0; i < left.length; i++) {
        if (raw.getInt16(i * 4, Endian.little) != left[i] ||
            raw.getInt16(i * 4 + 2, Endian.little) != right[i]) {
          fail("sample $i differs");
        }
      }
    });
  });
}
