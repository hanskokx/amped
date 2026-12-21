import "dart:async";
import "dart:math";
import "dart:typed_data";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";

import "aiff_track.dart" show DiscReadException;
import "audio_toc.dart";
import "cd_text.dart";
import "disc_audio_reader.dart";
import "disc_monitor.dart";
import "inserted_disc.dart";

/// What Amped asks of a CD drive, so the rest can be tested without one: the
/// drive of Linux and the drive of Windows are the real things.
abstract interface class CdDrive {
  /// The device's path, such as `/dev/sr0`.
  String get path;

  /// What is in the drive.
  CdMedia media();

  /// The table of contents of an audio disc, or null when there is none.
  AudioToc? toc();

  /// The CD-TEXT of the disc, or null when it has none or the drive won't
  /// say.
  CdText? text();

  /// Reads [count] sectors of audio from sector [first] (counted from the
  /// start of the first track). Throws a [DiscReadException] on a read error.
  Uint8List readAudio(int first, int count);

  void close();
}

/// What a drive has in it.
enum CdMedia { none, audio, mixed, data }

/// Finds audio CDs in the drives of a system, by asking each drive.
class CdDriveMonitor extends ChangeNotifier implements DiscMonitor {
  CdDriveMonitor({
    required this.paths,
    required this.open,
    this.interval = const Duration(seconds: 3),
    this.module = "CdDriveMonitor",
  });

  /// The devices to look at, asked for each time.
  final List<String> Function() paths;

  final String module;

  /// Opens the drive at a path; null where there is none.
  final CdDrive? Function(String path) open;

  final Duration interval;

  List<InsertedDisc> _discs = const [];
  Timer? _timer;
  bool _disposed = false;

  @override
  List<InsertedDisc> get value => _discs;

  @override
  void start() {
    _timer ??= Timer.periodic(interval, (_) => unawaited(refresh()));
    unawaited(refresh());
  }

  @override
  Future<void> refresh() async {
    final found = <InsertedDisc>[];
    for (final path in paths()) {
      final drive = open(path);
      if (drive == null) continue;
      try {
        final media = drive.media();
        if (media != CdMedia.audio && media != CdMedia.mixed) continue;
        final toc = drive.toc();
        if (toc == null) continue;
        found.add(
          InsertedDisc(
            mountPath: path,
            volumeName: "Audio CD",
            audio: toc,
            text: drive.text(),
          ),
        );
      } on Object catch (error) {
        Arcane.log(
          "Could not read the disc in the drive",
          level: Level.warning,
          module: module,
          metadata: {"path": path, "error": "$error"},
        );
      } finally {
        drive.close();
      }
    }
    if (_disposed) return;
    if (listEquals(found, _discs) &&
        _sameText(found, _discs) &&
        _sameToc(found, _discs)) {
      return;
    }
    _discs = found;
    notifyListeners();
  }

  /// A disc that was swapped in the same drive is another disc.
  static bool _sameToc(List<InsertedDisc> a, List<InsertedDisc> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].audio?.musicBrainzDiscId != b[i].audio?.musicBrainzDiscId) {
        return false;
      }
    }
    return true;
  }

  static bool _sameText(List<InsertedDisc> a, List<InsertedDisc> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].text?.album != b[i].text?.album) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}

/// Reads the tracks of an audio CD from the drive it is in.
class CdDriveReader implements DiscAudioReader {
  const CdDriveReader({required this.openDrive});

  /// Opens the drive at a path; null where there is none.
  final CdDrive? Function(String path) openDrive;

  /// How many sectors are asked for at a time.
  static const chunkSectors = 16;

  @override
  Future<TrackPcm> open(InsertedDisc disc, int number) async {
    final toc = disc.audio;
    final index = toc?.tracks.indexWhere((t) => t.number == number) ?? -1;
    if (toc == null || index < 0) {
      throw DiscReadException("Track $number is not on the disc");
    }
    return _DriveTrack(
      open: () => openDrive(disc.mountPath),
      first: toc.tracks[index].startFrame,
      sectors: toc.framesOf(number)!,
    );
  }
}

class _DriveTrack implements TrackPcm {
  _DriveTrack({required this.open, required this.first, required this.sectors});

  final CdDrive? Function() open;
  final int first;
  final int sectors;

  @override
  int get dataLength => sectors * audioSectorBytes;

  @override
  Stream<Uint8List> readPcm() async* {
    final drive = open();
    if (drive == null) throw const DiscReadException("The drive is gone");
    try {
      for (var done = 0; done < sectors;) {
        final count = min(CdDriveReader.chunkSectors, sectors - done);
        yield drive.readAudio(first + done, count);
        done += count;
        // Let the window draw between reads.
        await Future<void>.delayed(Duration.zero);
      }
    } finally {
      drive.close();
    }
  }
}
