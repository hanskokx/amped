import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_disc/amped_disc.dart";
import "package:flutter_test/flutter_test.dart";
import "package:path/path.dart" as p;

int _bcd(int value) => (value ~/ 10) << 4 | value % 10;

/// A `VTS_nn_0.IFO` with one program chain per entry of [chains]: its playing
/// time and its number of programs.
Uint8List titleSetIfo(List<({Duration time, int programs})> chains) {
  final bytes = Uint8List(2048 * 3);
  final data = ByteData.sublistView(bytes);
  bytes.setRange(0, 12, ascii.encode("DVDVIDEO-VTS"));
  // The program chain table is in sector 2.
  data.setUint32(0xcc, 2);
  const table = 2048 * 2;
  data.setUint16(table, chains.length);
  for (var i = 0; i < chains.length; i++) {
    final chain = 8 + chains.length * 8 + i * 32;
    data.setUint32(table + 8 + i * 8 + 4, chain);
    final at = table + chain;
    bytes[at + 2] = chains[i].programs;
    final time = chains[i].time;
    bytes[at + 4] = _bcd(time.inHours);
    bytes[at + 5] = _bcd(time.inMinutes % 60);
    bytes[at + 6] = _bcd(time.inSeconds % 60);
    // 25 frames a second.
    bytes[at + 7] = 0x40 | _bcd(12);
  }
  return bytes;
}

Uint8List videoManager() =>
    Uint8List(2048)..setRange(0, 12, ascii.encode("DVDVIDEO-VMG"));

/// Two sectors of video; with [scrambled] the first packet says so.
Uint8List vob({bool scrambled = false}) {
  final bytes = Uint8List(2048 * 2);
  for (final at in [0, 2048]) {
    bytes.setRange(at, at + 4, [0, 0, 1, 0xba]);
  }
  if (scrambled) bytes[0x14] = 0x10;
  return bytes;
}

void main() {
  late Directory disc;

  setUp(() => disc = Directory.systemTemp.createTempSync("dvd_test"));
  tearDown(() => disc.deleteSync(recursive: true));

  void write(String name, List<int> bytes) {
    final file = File(p.join(disc.path, "VIDEO_TS", name))
      ..createSync(recursive: true);
    file.writeAsBytesSync(bytes);
  }

  test(
    "reads the titles of a disc and picks the longest as the main one",
    () async {
      write("VIDEO_TS.IFO", videoManager());
      write(
        "VTS_01_0.IFO",
        titleSetIfo([
          (time: const Duration(minutes: 3, seconds: 5), programs: 2),
        ]),
      );
      write("VTS_01_1.VOB", vob());
      write(
        "VTS_02_0.IFO",
        titleSetIfo([
          (time: const Duration(minutes: 5), programs: 1),
          (
            time: const Duration(hours: 1, minutes: 52, seconds: 10),
            programs: 18,
          ),
        ]),
      );
      write("VTS_02_1.VOB", vob());
      write("VTS_02_2.VOB", vob());
      write("VTS_02_0.VOB", vob());

      final dvd = await const VideoDvdReader().read(disc.path);

      expect(dvd, isNotNull);
      expect(dvd!.titles.map((t) => t.number), [1, 2]);
      final main = dvd.mainTitle!;
      expect(main.number, 2);
      expect(
        main.duration,
        const Duration(hours: 1, minutes: 52, seconds: 10, milliseconds: 480),
      );
      expect(main.chapters, 18);
      expect(main.vobs.map(p.basename), ["VTS_02_1.VOB", "VTS_02_2.VOB"]);
      expect(main.encrypted, isFalse);
      expect(dvd.id, hasLength(16));
    },
  );

  test("finds the folder and files whatever their case", () async {
    write("video_ts.ifo", videoManager());
    write(
      "vts_01_0.ifo",
      titleSetIfo([(time: const Duration(minutes: 1), programs: 1)]),
    );
    write("vts_01_1.vob", vob());
    disc.listSync().single.renameSync(p.join(disc.path, "video_ts"));

    final dvd = await const VideoDvdReader().read(disc.path);

    expect(dvd?.titles, hasLength(1));
  });

  test("recognizes scrambled video, and does not read it", () async {
    write("VIDEO_TS.IFO", videoManager());
    write(
      "VTS_01_0.IFO",
      titleSetIfo([(time: const Duration(minutes: 90), programs: 12)]),
    );
    write("VTS_01_1.VOB", vob(scrambled: true));

    final dvd = await const VideoDvdReader().read(disc.path);

    expect(dvd!.mainTitle!.encrypted, isTrue);
  });

  test(
    "the id is the same for the same disc and differs between discs",
    () async {
      write("VIDEO_TS.IFO", videoManager());
      write(
        "VTS_01_0.IFO",
        titleSetIfo([(time: const Duration(minutes: 90), programs: 1)]),
      );
      write("VTS_01_1.VOB", vob());
      final first = await const VideoDvdReader().read(disc.path);
      final again = await const VideoDvdReader().read(disc.path);
      write(
        "VTS_01_0.IFO",
        titleSetIfo([(time: const Duration(minutes: 91), programs: 1)]),
      );
      final other = await const VideoDvdReader().read(disc.path);

      expect(again!.id, first!.id);
      expect(other!.id, isNot(first.id));
    },
  );

  test("a folder that is no video DVD is none", () async {
    expect(await const VideoDvdReader().read(disc.path), isNull);
    write("VIDEO_TS.IFO", Uint8List(2048));
    expect(await const VideoDvdReader().read(disc.path), isNull);
  });

  test("a title set without video or without a chain is left out", () async {
    write("VIDEO_TS.IFO", videoManager());
    write(
      "VTS_01_0.IFO",
      titleSetIfo([(time: const Duration(minutes: 1), programs: 1)]),
    );
    write("VTS_02_0.IFO", Uint8List(4096));
    write("VTS_02_1.VOB", vob());

    final dvd = await const VideoDvdReader().read(disc.path);

    expect(dvd!.titles, isEmpty);
    expect(dvd.mainTitle, isNull);
  });

  group("mounts", () {
    test("macOS: keeps the volumes of discs", () {
      final mounts = parseMacMounts("""
/dev/disk3s1s1 on / (apfs, sealed, local, read-only, journaled)
/dev/disk5 on /Volumes/THE MATRIX (udf, local, nodev, nosuid, read-only)
/dev/disk6 on /Volumes/AUDIO (cd9660, local, nodev, nosuid, read-only)
/dev/disk7 on /Volumes/Backup (apfs, local, nodev, nosuid)
""");
      expect(mounts, [
        (path: "/Volumes/THE MATRIX", label: "THE MATRIX"),
        (path: "/Volumes/AUDIO", label: "AUDIO"),
      ]);
    });

    test("Linux: keeps the file systems of discs and reads escapes", () {
      final mounts = parseLinuxMounts(
        "/dev/sda1 / ext4 rw 0 0\n"
        "/dev/sr0 /run/media/me/THE\\040MATRIX udf ro,nosuid 0 0\n"
        "/dev/sr1 /media/me/OTHER iso9660 ro 0 0\n",
      );
      expect(mounts, [
        (path: "/run/media/me/THE MATRIX", label: "THE MATRIX"),
        (path: "/media/me/OTHER", label: "OTHER"),
      ]);
    });
  });

  group("VideoDiscMonitor", () {
    test(
      "reads a disc once while it stays, and forgets it when it goes",
      () async {
        write("VIDEO_TS.IFO", videoManager());
        write(
          "VTS_01_0.IFO",
          titleSetIfo([(time: const Duration(minutes: 90), programs: 1)]),
        );
        write("VTS_01_1.VOB", vob());
        var present = true;
        final reads = <String>[];
        final monitor = VideoDiscMonitor(
          mounts: () async => [
            if (present) (path: disc.path, label: "THE_MATRIX"),
            (path: p.join(disc.path, "VIDEO_TS"), label: "NOT A DISC"),
          ],
          reader: _Counting(reads),
        );
        var notified = 0;
        monitor.addListener(() => notified++);

        await monitor.refresh();
        await monitor.refresh();

        expect(monitor.value, hasLength(1));
        expect(monitor.value.single.volumeName, "THE_MATRIX");
        expect(monitor.value.single.video, isNotNull);
        expect(notified, 1);
        expect(reads, hasLength(2));

        present = false;
        await monitor.refresh();
        expect(monitor.value, isEmpty);
        expect(notified, 2);
        monitor.dispose();
      },
    );
  });
}

class _Counting extends VideoDvdReader {
  const _Counting(this.reads);

  final List<String> reads;

  @override
  Future<VideoDvd?> read(String mountPath) {
    reads.add(mountPath);
    return super.read(mountPath);
  }
}
