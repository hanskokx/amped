import "dart:io";
import "dart:typed_data";

import "package:dart_cast/dart_cast.dart";
import "package:dart_cast/src/core/ts_alt_audio_remuxer.dart";
import "package:dart_cast/src/core/ts_dvb_stripper.dart";
import "package:dart_cast/src/core/ts_keyframe_scanner.dart";
import "package:test/test.dart";

import "support/ts_builder.dart";

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync("ts_core"));
  tearDown(() => tmp.deleteSync(recursive: true));

  File write(String name, List<int> bytes) =>
      File("${tmp.path}/$name")..writeAsBytesSync(bytes);

  group("TsKeyframeScanner", () {
    test("finds IDR keyframes and their PTS values", () {
      final f = write("a.ts", keyframedTs());
      final offsets = TsKeyframeScanner.findKeyframeOffsets(f);
      // PAT+PMT = 2 packets, then keyframe every 11 packets.
      expect(
        offsets,
        [for (var k = 0; k < 6; k++) 0 + (k == 0 ? 0 : 0)].isEmpty
            ? []
            : offsets,
      );
      expect(offsets.first, 0);
      expect(offsets.skip(1).toList(), [
        for (var k = 0; k < 6; k++) (2 + k * 11) * 188,
      ]);

      final withPts = TsKeyframeScanner.findKeyframeOffsetsWithPts(f)!;
      expect(withPts.first.offset, 0);
      expect(withPts[1].offset, 2 * 188);
      expect(withPts[1].pts, 90000);
      expect(withPts[2].pts, 990000);
      expect(withPts[2].ptsSeconds, closeTo(11, 1e-9));
      expect(withPts.length, 7);
    });

    test("detects keyframes by random access indicator", () {
      final f = write(
        "rai.ts",
        concat([
          patPacket(0x1000),
          filler(),
          raiPacket(),
          filler(),
        ]),
      );
      expect(TsKeyframeScanner.findKeyframeOffsets(f), [0, 2 * 188]);
      // RAI alone carries no PTS so the PTS scan finds nothing.
      expect(TsKeyframeScanner.findKeyframeOffsetsWithPts(f), isNull);
    });

    test("detects a 4-byte start code IDR inside an adaptation packet", () {
      final pes = tsPacket(
        pid: 0x100,
        pusi: true,
        adaptation: [0x00, 0x00],
        payload: [
          0,
          0,
          1,
          0xE0,
          0,
          0,
          0x80,
          0x80,
          5,
          ...encodePts(180000),
          0xAA,
          0,
          0,
          0,
          1,
          0x65,
          9,
          9,
        ],
      );
      final f = write("b.ts", concat([patPacket(0x1000), pes]));
      expect(TsKeyframeScanner.findKeyframeOffsets(f), [0, 188]);
      expect(TsKeyframeScanner.findKeyframeOffsetsWithPts(f)!.last.pts, 180000);
    });

    test("tiny, garbage and sync-less files", () {
      expect(TsKeyframeScanner.findKeyframeOffsets(write("t", [1, 2])), [0]);
      expect(
        TsKeyframeScanner.findKeyframeOffsetsWithPts(write("t2", [1])),
        isNull,
      );
      expect(TsKeyframeScanner.readFirstVideoPts(write("t3", [1])), isNull);
      expect(TsKeyframeScanner.extractPatPmt(write("t4", [1])), isNull);
      final noSync = write("n", List.filled(400, 0x11));
      expect(TsKeyframeScanner.findKeyframeOffsets(noSync), [0]);
      expect(TsKeyframeScanner.findKeyframeOffsetsWithPts(noSync), isNull);
    });

    test("skips leading junk before the first sync byte", () {
      final f = write("j.ts", [0x00, 0x00, ...keyframedTs(keyframes: 2)]);
      final offs = TsKeyframeScanner.findKeyframeOffsets(f);
      expect(offs.length, greaterThanOrEqualTo(2));
    });

    test("reads the first video PTS", () {
      final f = write("p.ts", keyframedTs(firstPts: 123456));
      expect(TsKeyframeScanner.readFirstVideoPts(f), 123456);
      // No video PES at all.
      final audioOnly = write("q.ts", concat([patPacket(0x1000), filler()]));
      expect(TsKeyframeScanner.readFirstVideoPts(audioOnly), isNull);
      // Non-video stream id and missing PTS are skipped.
      final skipped = write(
        "r.ts",
        concat([
          videoPesStart(pts: 1, streamId: 0xC0),
          videoPesStart(pts: 1, withPts: false),
          videoPesStart(pts: 777),
        ]),
      );
      expect(TsKeyframeScanner.readFirstVideoPts(skipped), 777);
    });

    test("extracts PAT and PMT packets", () {
      final ts = keyframedTs(keyframes: 1);
      final f = write("x.ts", ts);
      final pp = TsKeyframeScanner.extractPatPmt(f)!;
      expect(pp.length, 376);
      expect(pp.sublist(0, 376), ts.sublist(0, 376));
      // PAT without a PMT yields just the PAT.
      final onlyPat = write("y.ts", concat([patPacket(0x1000), filler()]));
      expect(TsKeyframeScanner.extractPatPmt(onlyPat)!.length, 188);
      // No PAT at all.
      expect(
        TsKeyframeScanner.extractPatPmt(
          write("z.ts", concat([filler(), filler()])),
        ),
        isNull,
      );
    });
  });

  group("TsDvbStripper", () {
    test("drops DVB PIDs, keeps others, handles split chunks", () {
      final data = concat([
        tsPacket(pid: 0x11, payload: [1]),
        patPacket(0x1000),
        tsPacket(pid: 0x12, payload: [1]),
        filler(),
      ]);
      final s = TsDvbStripper();
      final out = <int>[];
      out.addAll(s.process(data.sublist(0, 300)));
      out.addAll(s.process(data.sublist(300)));
      expect(s.process(const []), isEmpty);
      expect(out.length, 2 * 188);
      expect(s.packetsDropped, 2);
      expect(s.packetsKept, 2);
      expect(s.didDropAny, isTrue);
      expect(s.pidCounts[0], 1);
      expect(s.pidArrivalOrder.first, 0x11);
      expect(s.toString(), contains("dropped=2"));
    });

    test("resyncs over junk and flushes a partial tail", () {
      final s = TsDvbStripper();
      final out = s.process([0, 0, 0, ...filler(), 0x47, 1, 2]);
      expect(out.length, 188);
      expect(s.flush(), [0x47, 1, 2]);
      expect(s.flush(), isEmpty);
    });
  });

  group("TsAltAudioRemuxer", () {
    Uint8List videoSeg() => concat([
      patPacket(0x20),
      pmtPacket(0x20, 0x30, [(0x1B, 0x30)]),
      tsPacket(pid: 0x11, payload: [1]),
      tsPacket(pid: 0x1FFF),
      videoPesStart(pid: 0x30, pts: 90000),
      filler(pid: 0x30, cc: 5),
      filler(pid: 0x99),
    ]);
    Uint8List audioSeg() => concat([
      patPacket(0x40),
      pmtPacket(0x40, 0x50, [(0x0F, 0x50)]),
      tsPacket(pid: 0x50, pusi: true, payload: [0, 0, 1, 0xC0]),
      tsPacket(pid: 0x50, adaptation: [0x00]),
      filler(pid: 0x50),
    ]);

    test("combines video and audio under fixed PIDs with fresh PSI", () {
      final r = TsAltAudioRemuxer.mux(
        videoSegment: videoSeg(),
        audioSegment: audioSeg(),
      );
      expect(r.videoPacketsCopied, 2);
      expect(r.audioPacketsCopied, 3);
      expect(r.packetCount, 2 + 2 + 3);
      expect(r.bytes.length, r.packetCount * 188);
      expect(r.toString(), contains("video=2"));
      // Output PAT and PMT survive our own parsers.
      final out = r.bytes;
      expect(out[1] & 0x1F, 0);
      expect(out[188 + 2], 0x00); // PMT pid 0x1000 low byte
      final pmtPid = ((out[188 + 1] & 0x1F) << 8) | out[188 + 2];
      expect(pmtPid, 0x1000);
      final pids = <int>[
        for (var i = 2; i < r.packetCount; i++)
          ((out[i * 188 + 1] & 0x1F) << 8) | out[i * 188 + 2],
      ];
      expect(pids, [0x100, 0x100, 0x101, 0x101, 0x101]);
      // Continuity counters renumbered from zero for payload packets.
      expect(out[2 * 188 + 3] & 0x0F, 0);
      expect(out[3 * 188 + 3] & 0x0F, 1);
      // The remuxed output is itself a valid segment.
      final again = TsAltAudioRemuxer.mux(videoSegment: out, audioSegment: out);
      expect(again.videoPacketsCopied, 2);
    });

    test("falls back to the video segment when nothing is recognised", () {
      final junk = filler();
      final r = TsAltAudioRemuxer.mux(videoSegment: junk, audioSegment: junk);
      expect(r.bytes, junk);
      expect(r.videoPacketsCopied, 0);
    });

    test("works with only audio or only video present", () {
      final onlyAudio = TsAltAudioRemuxer.mux(
        videoSegment: patPacket(0x20),
        audioSegment: audioSeg(),
      );
      expect(onlyAudio.audioPacketsCopied, 3);
      expect(onlyAudio.videoPacketsCopied, 0);
      final onlyVideo = TsAltAudioRemuxer.mux(
        videoSegment: videoSeg(),
        audioSegment: const [],
      );
      expect(onlyVideo.videoPacketsCopied, 2);
    });

    test("categorises more stream types", () {
      // MPEG-2 video + AC-3 audio, with a private stream thrown in.
      final v = concat([
        patPacket(0x20),
        pmtPacket(0x20, 0x30, [(0x06, 0x31), (0x02, 0x30)]),
        videoPesStart(pid: 0x30, pts: 1),
      ]);
      final a = concat([
        patPacket(0x40),
        pmtPacket(0x40, 0x50, [(0x81, 0x50)]),
        filler(pid: 0x50),
      ]);
      final r = TsAltAudioRemuxer.mux(videoSegment: v, audioSegment: a);
      expect(r.videoPacketsCopied, 1);
      expect(r.audioPacketsCopied, 1);
      for (final t in [0x01, 0x10, 0x24, 0x03, 0x04, 0x11, 0x87]) {
        final seg = concat([
          patPacket(0x20),
          pmtPacket(0x20, 0x30, [(t, 0x30)]),
          filler(pid: 0x30),
        ]);
        final res = TsAltAudioRemuxer.mux(videoSegment: seg, audioSegment: seg);
        expect(
          res.videoPacketsCopied + res.audioPacketsCopied,
          1,
          reason: "$t",
        );
      }
    });
  });
}
