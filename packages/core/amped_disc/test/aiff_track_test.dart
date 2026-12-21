import "dart:io";
import "dart:typed_data";

import "package:amped_disc/amped_disc.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path/path.dart" as p;

/// An AIFF file of CD audio holding [samples] (big-endian 16-bit).
Uint8List _aiff(List<int> samples, {int channels = 2, int bits = 16}) {
  final data = ByteData(samples.length * 2);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(i * 2, samples[i]);
  }
  final comm = ByteData(18)
    ..setUint16(0, channels)
    ..setUint32(2, samples.length ~/ 2)
    ..setUint16(6, bits);
  final out = BytesBuilder()
    ..add("FORM".codeUnits)
    ..add(
      (ByteData(4)..setUint32(0, 4 + 8 + 18 + 8 + 8 + data.lengthInBytes))
          .buffer
          .asUint8List(),
    )
    ..add("AIFF".codeUnits)
    ..add("COMM".codeUnits)
    ..add((ByteData(4)..setUint32(0, 18)).buffer.asUint8List())
    ..add(comm.buffer.asUint8List())
    ..add("SSND".codeUnits)
    ..add(
      (ByteData(4)..setUint32(0, 8 + data.lengthInBytes)).buffer.asUint8List(),
    )
    ..add(Uint8List(8))
    ..add(data.buffer.asUint8List());
  return out.toBytes();
}

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync("aiff"));
  tearDown(() => folder.deleteSync(recursive: true));

  test("the samples come out little-endian", () async {
    final file = File(p.join(folder.path, "1 Audio Track.aiff"))
      ..writeAsBytesSync(_aiff([1, -2, 0x0102, 0x7fff]));

    final track = await AiffTrack.open(file);
    final pcm = BytesBuilder();
    await for (final chunk in track.readPcm()) {
      pcm.add(chunk);
    }

    expect(track.dataLength, 8);
    final out = ByteData.sublistView(pcm.toBytes());
    expect(
      [for (var i = 0; i < 4; i++) out.getInt16(i * 2, Endian.little)],
      [1, -2, 0x0102, 0x7fff],
    );
  });

  test("a track that is not CD audio is refused", () async {
    final file = File(p.join(folder.path, "1.aiff"))
      ..writeAsBytesSync(_aiff([1, 2], channels: 1));
    await expectLater(
      AiffTrack.open(file),
      throwsA(isA<DiscReadException>()),
    );
    final text = File(p.join(folder.path, "2.aiff"))
      ..writeAsStringSync("not audio at all");
    await expectLater(
      AiffTrack.open(text),
      throwsA(isA<DiscReadException>()),
    );
  });

  test("a file the drive cut short plays what is there", () async {
    final bytes = _aiff(List.filled(100, 5));
    final file = File(p.join(folder.path, "1.aiff"))
      ..writeAsBytesSync(bytes.sublist(0, bytes.length - 50));
    final track = await AiffTrack.open(file);
    expect(track.dataLength, 150);
  });

  test("a track is found by its number, not by its name", () async {
    File(p.join(folder.path, "2 Audio Track.aiff")).writeAsBytesSync([]);
    File(p.join(folder.path, "12 Audio Track.aiff")).writeAsBytesSync([]);
    File(p.join(folder.path, "3 Spoor.aif")).writeAsBytesSync([]);
    expect(
      (await macTrackFile(folder.path, 2))!.path,
      endsWith("2 Audio Track.aiff"),
    );
    expect((await macTrackFile(folder.path, 3))!.path, endsWith("3 Spoor.aif"));
    expect(await macTrackFile(folder.path, 1), isNull);
  });

  test("a WAV header holds the length of the audio", () {
    final header = ByteData.sublistView(cdWavHeader(1000));
    expect(header.getUint32(4, Endian.little), 1036);
    expect(header.getUint32(24, Endian.little), cdSampleRate);
    expect(header.getUint32(40, Endian.little), 1000);
  });

  test("a file that is not there is a read error, with its cause", () async {
    await expectLater(
      AiffTrack.open(File("/no/such/track.aiff")),
      throwsA(
        isA<DiscReadException>()
            .having((e) => e.cause, "cause", isNotNull)
            .having((e) => e.toString(), "text", contains("Could not open")),
      ),
    );
  });

  test("the Mac reader refuses a track the disc does not show", () async {
    final folder = Directory.systemTemp.createTempSync("aiffreader");
    addTearDown(() => folder.deleteSync(recursive: true));
    await expectLater(
      const MacDiscAudioReader().open(
        InsertedDisc(mountPath: folder.path, volumeName: "Audio CD"),
        3,
      ),
      throwsA(isA<DiscReadException>()),
    );
  });
}
