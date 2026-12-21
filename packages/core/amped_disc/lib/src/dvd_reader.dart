import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:amped_logging/amped_logging.dart";
import "package:crypto/crypto.dart";
import "package:meta/meta.dart";
import "package:path/path.dart" as p;

import "video_dvd.dart";

/// Reads the structure of a video DVD: its IFO files (which title sets there
/// are and how long they play) and whether its video is scrambled. Nothing
/// here decrypts: a scrambled title is only recognized, so the app can say
/// it cannot play it.
class VideoDvdReader {
  const VideoDvdReader();

  static const _sector = 2048;

  /// How many sectors from the start of a title's video are looked at for the
  /// scrambling flag.
  static const _probeSectors = 64;

  /// The disc whose root folder is [mountPath], or null when it is no video
  /// DVD (no `VIDEO_TS/VIDEO_TS.IFO`).
  Future<VideoDvd?> read(String mountPath) async {
    try {
      final folder = await _child(Directory(mountPath), "VIDEO_TS");
      if (folder is! Directory) return null;
      final manager = await _child(folder, "VIDEO_TS.IFO");
      if (manager is! File) return null;
      final managerBytes = await manager.readAsBytes();
      if (!_hasMagic(managerBytes, "DVDVIDEO-VMG")) return null;
      final names = {
        for (final entry in await folder.list().toList())
          p.basename(entry.path).toUpperCase(): entry.path,
      };
      final hash = <int>[...managerBytes];
      final titles = <DvdTitle>[];
      for (var number = 1; number <= 99; number++) {
        final suffix = number.toString().padLeft(2, "0");
        final ifo = names["VTS_${suffix}_0.IFO"];
        if (ifo == null) continue;
        final bytes = await File(ifo).readAsBytes();
        hash.addAll(bytes);
        final info = parseTitleSet(bytes);
        final vobs = [
          for (var part = 1; part <= 9; part++)
            ?names["VTS_${suffix}_$part.VOB"],
        ];
        if (info == null || vobs.isEmpty) continue;
        titles.add(
          DvdTitle(
            number: number,
            vobs: vobs,
            duration: info.duration,
            chapters: info.chapters,
            encrypted: await _scrambled(vobs.first),
          ),
        );
      }
      return VideoDvd(
        id: sha1.convert(hash).toString().substring(0, 16),
        titles: titles,
      );
    } on FileSystemException catch (error) {
      Arcane.log(
        "Could not read the video DVD",
        level: Level.warning,
        module: "VideoDvdReader",
        metadata: {"path": mountPath, "error": "$error"},
      );
      return null;
    }
  }

  /// The entry of [folder] named [name] in any case, or null.
  Future<FileSystemEntity?> _child(Directory folder, String name) async {
    await for (final entry in folder.list(followLinks: false)) {
      if (p.basename(entry.path).toUpperCase() == name) return entry;
    }
    return null;
  }

  Future<bool> _scrambled(String vob) async {
    final file = await File(vob).open();
    try {
      final bytes = await file.read(_probeSectors * _sector);
      return isScrambled(bytes);
    } finally {
      await file.close();
    }
  }

  /// Whether any sector of [bytes] that starts a program stream pack has the
  /// scrambling flag of its first packet set (what a CSS-protected disc's
  /// video sectors look like without the keys).
  @visibleForTesting
  static bool isScrambled(Uint8List bytes) {
    for (var at = 0; at + 0x15 <= bytes.length; at += _sector) {
      final pack =
          bytes[at] == 0 &&
          bytes[at + 1] == 0 &&
          bytes[at + 2] == 1 &&
          bytes[at + 3] == 0xba;
      if (pack && bytes[at + 0x14] & 0x30 != 0) return true;
    }
    return false;
  }

  static bool _hasMagic(Uint8List bytes, String magic) =>
      bytes.length >= magic.length &&
      ascii.decode(bytes.sublist(0, magic.length), allowInvalid: true) == magic;

  /// How long the title set in [ifo] (a `VTS_nn_0.IFO`) plays and how many
  /// chapters it has: those of its longest program chain. Null when [ifo] is
  /// not a title set information file or has no chain.
  @visibleForTesting
  static ({Duration duration, int chapters})? parseTitleSet(Uint8List ifo) {
    if (!_hasMagic(ifo, "DVDVIDEO-VTS") || ifo.length < 0xd0) return null;
    final data = ByteData.sublistView(ifo);
    final table = data.getUint32(0xcc) * _sector;
    if (table == 0 || table + 8 > ifo.length) return null;
    final count = data.getUint16(table);
    Duration? best;
    var chapters = 0;
    for (var i = 0; i < count; i++) {
      final entry = table + 8 + i * 8;
      if (entry + 8 > ifo.length) break;
      final chain = table + data.getUint32(entry + 4);
      if (chain + 8 > ifo.length) continue;
      final duration = _playbackTime(ifo, chain + 4);
      if (best == null || duration > best) {
        best = duration;
        chapters = ifo[chain + 2];
      }
    }
    return best == null ? null : (duration: best, chapters: chapters);
  }

  static int _bcd(int byte) => (byte >> 4) * 10 + (byte & 0xf);

  /// A playback time: hours, minutes, seconds and frames in BCD, the top two
  /// bits of the frames byte telling the frame rate (3 is 30, 1 is 25).
  static Duration _playbackTime(Uint8List bytes, int at) {
    final fps = bytes[at + 3] >> 6 == 3 ? 30 : 25;
    final frames = _bcd(bytes[at + 3] & 0x3f);
    return Duration(
      hours: _bcd(bytes[at]),
      minutes: _bcd(bytes[at + 1]),
      seconds: _bcd(bytes[at + 2]),
      milliseconds: frames * 1000 ~/ fps,
    );
  }
}
