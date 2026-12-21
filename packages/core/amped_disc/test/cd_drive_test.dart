import "dart:typed_data";

import "package:amped_disc/amped_disc.dart";
import "package:flutter_test/flutter_test.dart";

class _Drive implements CdDrive {
  _Drive(this.path, {this.mediaIs = CdMedia.audio, this.failAt});

  @override
  final String path;
  final CdMedia mediaIs;
  final int? failAt;
  bool closed = false;
  final reads = <(int, int)>[];

  static final table = AudioToc(
    tracks: const [
      AudioTocTrack(number: 1, startFrame: 0),
      AudioTocTrack(number: 2, startFrame: 40),
    ],
    leadOutFrame: 100,
  );

  @override
  CdMedia media() => mediaIs;

  @override
  AudioToc? toc() => table;

  @override
  CdText? text() => const CdText(album: "Album");

  @override
  Uint8List readAudio(int first, int count) {
    reads.add((first, count));
    if (failAt != null && first <= failAt! && failAt! < first + count) {
      throw const DiscReadException("scratch");
    }
    return Uint8List(count * audioSectorBytes)..fillRange(0, count, first);
  }

  @override
  void close() => closed = true;
}

void main() {
  test(
    "an audio disc is found, with its text, and the drive is let go",
    () async {
      final drives = <String, _Drive>{
        "/a": _Drive("/a"),
        "/b": _Drive("/b", mediaIs: CdMedia.data),
        "/c": _Drive("/c", mediaIs: CdMedia.none),
      };
      final monitor = CdDriveMonitor(
        paths: () => ["/a", "/b", "/c", "/missing"],
        open: (path) => drives[path],
      );
      var heard = 0;
      monitor.addListener(() => heard++);
      await monitor.refresh();
      expect(monitor.value.map((d) => d.mountPath), ["/a"]);
      expect(monitor.value.single.text?.album, "Album");
      expect(monitor.value.single.audio?.tracks.length, 2);
      expect(drives.values.every((d) => d.closed), isTrue);
      expect(heard, 1);
      await monitor.refresh();
      expect(heard, 1, reason: "the same disc is not news");
      monitor.dispose();
    },
  );

  test("a disc ejected, or swapped in the same drive, is news", () async {
    var drive = _Drive("/a");
    final monitor = CdDriveMonitor(
      paths: () => ["/a"],
      open: (path) => drive,
    );
    var heard = 0;
    monitor.addListener(() => heard++);
    await monitor.refresh();
    drive = _Drive("/a", mediaIs: CdMedia.none);
    await monitor.refresh();
    expect(monitor.value, isEmpty);
    expect(heard, 2);
    monitor.dispose();
  });

  test("a track is read in chunks, to its end", () async {
    final drive = _Drive("/a");
    final reader = CdDriveReader(openDrive: (_) => drive);
    final disc = InsertedDisc(
      mountPath: "/a",
      volumeName: "Audio CD",
      audio: _Drive.table,
    );
    final pcm = await reader.open(disc, 2);
    expect(pcm.dataLength, 60 * audioSectorBytes);
    final bytes = await pcm.readPcm().fold<int>(0, (n, c) => n + c.length);
    expect(bytes, pcm.dataLength);
    expect(drive.reads.first.$1, 40);
    expect(drive.reads.map((r) => r.$2).reduce((a, b) => a + b), 60);
    expect(drive.closed, isTrue);
  });

  test("a scratch is a read error, and the drive is still let go", () async {
    final drive = _Drive("/a", failAt: 50);
    final reader = CdDriveReader(openDrive: (_) => drive);
    final disc = InsertedDisc(
      mountPath: "/a",
      volumeName: "Audio CD",
      audio: _Drive.table,
    );
    final pcm = await reader.open(disc, 2);
    await expectLater(
      pcm.readPcm().drain<void>(),
      throwsA(isA<DiscReadException>()),
    );
    expect(drive.closed, isTrue);
  });

  test("a track the disc does not have is refused", () async {
    final reader = CdDriveReader(openDrive: (_) => _Drive("/a"));
    final disc = InsertedDisc(
      mountPath: "/a",
      volumeName: "Audio CD",
      audio: _Drive.table,
    );
    await expectLater(reader.open(disc, 9), throwsA(isA<DiscReadException>()));
  });

  group("the table of contents of Windows", () {
    Uint8List table(List<(int number, int control, int m, int s, int f)> rows) {
      final out = Uint8List(804);
      final length = 2 + rows.length * 8;
      out[0] = length >> 8;
      out[1] = length & 0xff;
      out[2] = 1;
      out[3] = rows.length - 1;
      for (final (i, row) in rows.indexed) {
        final at = 4 + i * 8;
        out[at + 1] = row.$2;
        out[at + 2] = row.$1;
        out[at + 5] = row.$3;
        out[at + 6] = row.$4;
        out[at + 7] = row.$5;
      }
      return out;
    }

    test("gives the audio tracks and the lead-out, from addresses in MSF", () {
      // 00:02:00 is the first sector of the first track; track 2 is 6 s on.
      final toc = WindowsCdDrive.tocFrom(
        table([(1, 0, 0, 2, 0), (2, 0, 0, 8, 0), (0xaa, 0, 0, 12, 0)]),
      )!;
      expect(toc.tracks.map((t) => t.startFrame), [0, 450]);
      expect(toc.leadOutFrame, 750);
    });

    test("leaves a data track out", () {
      final toc = WindowsCdDrive.tocFrom(
        table([(1, 0, 0, 2, 0), (2, 4, 0, 8, 0), (0xaa, 0, 0, 12, 0)]),
      )!;
      expect(toc.tracks.map((t) => t.number), [1]);
    });

    test("gives nothing for a data disc or an empty answer", () {
      expect(
        WindowsCdDrive.tocFrom(table([(1, 4, 0, 2, 0), (0xaa, 4, 0, 12, 0)])),
        isNull,
      );
      expect(WindowsCdDrive.tocFrom(Uint8List(804)), isNull);
    });
  });

  test("a drive that fails is logged and left out, and let go", () async {
    final broken = _FailingDrive("/a");
    final monitor = CdDriveMonitor(paths: () => ["/a"], open: (_) => broken);
    await monitor.refresh();
    expect(monitor.value, isEmpty);
    expect(broken.closed, isTrue);
    monitor.dispose();
  });

  test("a drive with no table of contents is left out", () async {
    final monitor = CdDriveMonitor(
      paths: () => ["/a"],
      open: (_) => _NoTocDrive("/a"),
    );
    await monitor.refresh();
    expect(monitor.value, isEmpty);
    monitor.dispose();
  });

  test(
    "starting looks at once, and again every interval, until disposed",
    () async {
      var asked = 0;
      final monitor = CdDriveMonitor(
        paths: () {
          asked++;
          return const [];
        },
        open: (_) => null,
        interval: const Duration(milliseconds: 10),
      )..start();
      monitor.start();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(asked, greaterThan(2));
      monitor.dispose();
      final after = asked;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(asked, after);
    },
  );

  test("a track that is not on the disc is refused", () async {
    const reader = CdDriveReader(openDrive: _Drive.new);
    final disc = InsertedDisc(
      mountPath: "/a",
      volumeName: "Audio CD",
      audio: _Drive.table,
    );
    await expectLater(reader.open(disc, 9), throwsA(isA<DiscReadException>()));
    await expectLater(
      reader.open(
        const InsertedDisc(mountPath: "/a", volumeName: "Data"),
        1,
      ),
      throwsA(isA<DiscReadException>()),
    );
  });

  test("a track read with the drive gone fails", () async {
    final reader = CdDriveReader(openDrive: (_) => null);
    final disc = InsertedDisc(
      mountPath: "/a",
      volumeName: "Audio CD",
      audio: _Drive.table,
    );
    final track = await reader.open(disc, 1);
    await expectLater(
      track.readPcm().toList(),
      throwsA(isA<DiscReadException>()),
    );
  });
}

class _FailingDrive extends _Drive {
  _FailingDrive(super.path);

  @override
  CdMedia media() => throw StateError("no answer");
}

class _NoTocDrive extends _Drive {
  _NoTocDrive(super.path);

  @override
  AudioToc? toc() => null;
}
