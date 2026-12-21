import "dart:ffi";
import "dart:io";
import "dart:math";
import "dart:typed_data";

import "package:ffi/ffi.dart";

import "aiff_track.dart" show DiscReadException;
import "audio_toc.dart";
import "cd_drive.dart";
import "cd_text.dart";
import "disc_audio_reader.dart";
import "disc_monitor.dart";

/// Finds audio CDs in the drives of Linux (`/dev/sr0` and on).
class LinuxDiscMonitor extends CdDriveMonitor {
  LinuxDiscMonitor({
    List<String> paths = defaultPaths,
    super.open = LinuxCdDrive.tryOpen,
    super.interval,
  }) : super(paths: () => paths, module: "LinuxDiscMonitor");

  static const defaultPaths = ["/dev/sr0", "/dev/sr1", "/dev/sr2", "/dev/sr3"];
}

/// Reads the tracks of an audio CD from the drive of Linux it is in.
class LinuxDiscAudioReader extends CdDriveReader {
  const LinuxDiscAudioReader({super.openDrive = LinuxCdDrive.tryOpen});
}

/// A CD drive of Linux, talked to with the `ioctl`s of the kernel's cdrom
/// driver (and one SCSI command for CD-TEXT).
class LinuxCdDrive implements CdDrive {
  LinuxCdDrive._(this.path, this._fd);

  /// Opens the drive at [path]; null when there is no such device or it
  /// can't be opened.
  static CdDrive? tryOpen(String path) {
    if (!Platform.isLinux || !File(path).existsSync()) return null;
    final name = path.toNativeUtf8();
    try {
      // Without O_NONBLOCK, opening an empty drive fails.
      final fd = _open(name, _readOnly | _nonBlock);
      return fd < 0 ? null : LinuxCdDrive._(path, fd);
    } finally {
      malloc.free(name);
    }
  }

  @override
  final String path;
  final int _fd;

  static final _libc = DynamicLibrary.process();
  static final _open = _libc
      .lookupFunction<
        Int32 Function(Pointer<Utf8>, Int32),
        int Function(Pointer<Utf8>, int)
      >(
        "open",
      );
  static final _close = _libc
      .lookupFunction<Int32 Function(Int32), int Function(int)>("close");
  static final _ioctl = _libc
      .lookupFunction<
        Int32 Function(Int32, UnsignedLong, VarArgs<(Pointer<Void>,)>),
        int Function(int, int, Pointer<Void>)
      >("ioctl");

  static const _readOnly = 0;
  static const _nonBlock = 0x800;

  static const _readTocHeader = 0x5305;
  static const _readTocEntry = 0x5306;
  static const _readAudio = 0x530e;
  static const _driveStatus = 0x5326;
  static const _discStatus = 0x5327;
  static const _sgIo = 0x2285;

  static const _currentSlot = 0x7fffffff;
  static const _discOk = 4;
  static const _statusAudio = 100;
  static const _statusMixed = 105;
  static const _statusData = {101, 102, 103, 104};
  static const _leadOut = 0xaa;
  static const _lbaFormat = 1;
  static const _dataTrack = 0x4;

  @override
  CdMedia media() {
    final drive = _ioctl(
      _fd,
      _driveStatus,
      Pointer<Void>.fromAddress(_currentSlot),
    );
    if (drive != _discOk) return CdMedia.none;
    final disc = _ioctl(
      _fd,
      _discStatus,
      Pointer<Void>.fromAddress(_currentSlot),
    );
    if (disc == _statusAudio) return CdMedia.audio;
    if (disc == _statusMixed) return CdMedia.mixed;
    return _statusData.contains(disc) ? CdMedia.data : CdMedia.none;
  }

  @override
  AudioToc? toc() {
    final header = calloc<Uint8>(2);
    final entry = calloc<Uint8>(12);
    try {
      if (_ioctl(_fd, _readTocHeader, header.cast()) != 0) return null;
      final first = header[0];
      final last = header[1];
      ({int control, int lba})? read(int track) {
        entry[0] = track;
        entry[2] = _lbaFormat;
        if (_ioctl(_fd, _readTocEntry, entry.cast()) != 0) return null;
        final lba = entry.cast<Int32>().elementAt(1).value;
        return (control: entry[1] >> 4, lba: lba);
      }

      final tracks = <AudioTocTrack>[];
      for (var number = first; number <= last; number++) {
        final item = read(number);
        if (item == null) return null;
        if (item.control & _dataTrack != 0) continue;
        tracks.add(AudioTocTrack(number: number, startFrame: item.lba));
      }
      final end = read(_leadOut);
      if (tracks.isEmpty || end == null) return null;
      return AudioToc(tracks: tracks, leadOutFrame: end.lba);
    } finally {
      calloc.free(header);
      calloc.free(entry);
    }
  }

  @override
  CdText? text() {
    const size = 4 + 2048 * CdText.packSize;
    final buffer = calloc<Uint8>(size);
    final cdb = calloc<Uint8>(10);
    final sense = calloc<Uint8>(32);
    final request = calloc<Uint8>(88);
    try {
      // READ TOC/PMA/ATIP, format 5: CD-TEXT.
      cdb[0] = 0x43;
      cdb[2] = 5;
      cdb[7] = size >> 8;
      cdb[8] = size & 0xff;
      final header = request.cast<Int32>();
      header[0] = 0x53; // 'S'
      header[1] = -3; // from the device
      request[8] = 10;
      request[9] = 32;
      request.cast<Uint32>().elementAt(3).value = size;
      final pointers = request.cast<Pointer<Void>>();
      pointers[2] = buffer.cast();
      pointers[3] = cdb.cast();
      pointers[4] = sense.cast();
      request.cast<Uint32>().elementAt(10).value = 10000; // ms
      if (_ioctl(_fd, _sgIo, request.cast()) != 0) return null;
      // The status of the command itself is a byte at 64.
      if (request[64] != 0) return null;
      final length = (buffer[0] << 8) | buffer[1];
      final packs = max(0, min(length - 2, size - 4));
      if (packs < CdText.packSize) return null;
      final text = CdText.parse(
        Uint8List.fromList(buffer.asTypedList(size).sublist(4, 4 + packs)),
      );
      return text.isEmpty ? null : text;
    } finally {
      calloc.free(buffer);
      calloc.free(cdb);
      calloc.free(sense);
      calloc.free(request);
    }
  }

  @override
  Uint8List readAudio(int first, int count) {
    final buffer = calloc<Uint8>(count * audioSectorBytes);
    final request = calloc<Uint8>(24);
    try {
      request.cast<Int32>()[0] = first; // as a sector number
      request[4] = _lbaFormat;
      request.cast<Int32>()[2] = count;
      request.cast<Pointer<Void>>()[2] = buffer.cast();
      if (_ioctl(_fd, _readAudio, request.cast()) != 0) {
        throw DiscReadException("The drive could not read sector $first");
      }
      return Uint8List.fromList(buffer.asTypedList(count * audioSectorBytes));
    } finally {
      calloc.free(buffer);
      calloc.free(request);
    }
  }

  @override
  void close() => _close(_fd);
}
