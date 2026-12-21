import "dart:ffi";
import "dart:io";
import "dart:typed_data";

import "package:ffi/ffi.dart";
import "package:meta/meta.dart";

import "aiff_track.dart" show DiscReadException;
import "audio_toc.dart";
import "cd_drive.dart";
import "cd_text.dart";

/// Finds audio CDs in the drives of Windows, a drive letter at a time.
class WindowsDiscMonitor extends CdDriveMonitor {
  WindowsDiscMonitor({
    super.paths = WindowsCdDrive.drivePaths,
    super.open = WindowsCdDrive.tryOpen,
    super.interval,
  }) : super(module: "WindowsDiscMonitor");
}

/// Reads the tracks of an audio CD from the drive of Windows it is in.
class WindowsDiscAudioReader extends CdDriveReader {
  const WindowsDiscAudioReader({super.openDrive = WindowsCdDrive.tryOpen});
}

/// A CD drive of Windows, talked to with `DeviceIoControl` on the drive's
/// device (`\\.\D:`).
class WindowsCdDrive implements CdDrive {
  WindowsCdDrive._(this.path, this._handle);

  /// The device paths of the CD drives, such as `\\.\D:`.
  static List<String> drivePaths() {
    if (!Platform.isWindows) return const [];
    final letters = _getLogicalDrives();
    final found = <String>[];
    for (var i = 0; i < 26; i++) {
      if (letters & (1 << i) == 0) continue;
      final letter = String.fromCharCode(0x41 + i);
      final root = "$letter:\\".toNativeUtf16();
      try {
        if (_getDriveType(root) == _driveCdRom) found.add("\\\\.\\$letter:");
      } finally {
        malloc.free(root);
      }
    }
    return found;
  }

  /// Opens the drive at the device [path]; null when it can't be opened.
  static CdDrive? tryOpen(String path) {
    if (!Platform.isWindows) return null;
    final name = path.toNativeUtf16();
    try {
      final handle = _createFile(
        name,
        _genericRead,
        _shareReadWrite,
        nullptr,
        _openExisting,
        0,
        0,
      );
      return handle == _invalidHandle ? null : WindowsCdDrive._(path, handle);
    } finally {
      malloc.free(name);
    }
  }

  @override
  final String path;
  final int _handle;

  static final _kernel = DynamicLibrary.open("kernel32.dll");
  static final _createFile = _kernel
      .lookupFunction<
        IntPtr Function(
          Pointer<Utf16>,
          Uint32,
          Uint32,
          Pointer<Void>,
          Uint32,
          Uint32,
          IntPtr,
        ),
        int Function(Pointer<Utf16>, int, int, Pointer<Void>, int, int, int)
      >("CreateFileW");
  static final _closeHandle = _kernel
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>(
        "CloseHandle",
      );
  static final _deviceIoControl = _kernel
      .lookupFunction<
        Int32 Function(
          IntPtr,
          Uint32,
          Pointer<Void>,
          Uint32,
          Pointer<Void>,
          Uint32,
          Pointer<Uint32>,
          Pointer<Void>,
        ),
        int Function(
          int,
          int,
          Pointer<Void>,
          int,
          Pointer<Void>,
          int,
          Pointer<Uint32>,
          Pointer<Void>,
        )
      >("DeviceIoControl");
  static final _getLogicalDrives = _kernel
      .lookupFunction<Uint32 Function(), int Function()>("GetLogicalDrives");
  static final _getDriveType = _kernel
      .lookupFunction<
        Uint32 Function(Pointer<Utf16>),
        int Function(Pointer<Utf16>)
      >(
        "GetDriveTypeW",
      );

  static const _driveCdRom = 5;
  static const _genericRead = 0x80000000;
  static const _shareReadWrite = 3;
  static const _openExisting = 3;
  static const _invalidHandle = -1;

  static const _checkVerify = 0x002d4800;
  static const _readToc = 0x00024000;
  static const _readTocEx = 0x00024054;
  static const _rawRead = 0x0002403e;

  static const _tocSize = 804;
  static const _cdDaMode = 2;
  static const _leadOut = 0xaa;
  static const _dataTrack = 0x4;
  static const _cdTextFormat = 5;

  bool _control(
    int code,
    Pointer<Void> input,
    int inputSize,
    Pointer<Void> output,
    int outputSize,
    Pointer<Uint32> returned,
  ) =>
      _deviceIoControl(
        _handle,
        code,
        input,
        inputSize,
        output,
        outputSize,
        returned,
        nullptr,
      ) !=
      0;

  /// The table of contents as the drive gives it: [_tocSize] bytes, or null.
  Uint8List? _rawToc() {
    final out = calloc<Uint8>(_tocSize);
    final returned = calloc<Uint32>();
    try {
      if (!_control(_readToc, nullptr, 0, out.cast(), _tocSize, returned)) {
        return null;
      }
      return Uint8List.fromList(out.asTypedList(_tocSize));
    } finally {
      calloc.free(out);
      calloc.free(returned);
    }
  }

  @override
  CdMedia media() {
    final returned = calloc<Uint32>();
    try {
      if (!_control(_checkVerify, nullptr, 0, nullptr, 0, returned)) {
        return CdMedia.none;
      }
    } finally {
      calloc.free(returned);
    }
    final toc = _rawToc();
    if (toc == null) return CdMedia.none;
    final entries = _entries(toc);
    if (entries == null) return CdMedia.none;
    final audio = entries.where((e) => e.control & _dataTrack == 0).length;
    final data = entries.where((e) => e.control & _dataTrack != 0).length;
    if (audio > 0) return data > 0 ? CdMedia.mixed : CdMedia.audio;
    return data > 0 ? CdMedia.data : CdMedia.none;
  }

  /// The entries of the table, the lead-out last, or null when it has none.
  static List<({int number, int control, int lba})>? _entries(Uint8List toc) {
    final length = (toc[0] << 8) | toc[1];
    final first = toc[2];
    final last = toc[3];
    if (last < first || length < 2) return null;
    final entries = <({int number, int control, int lba})>[];
    for (var i = 0; i <= last - first + 1 && 4 + i * 8 + 8 <= toc.length; i++) {
      final at = 4 + i * 8;
      final number = toc[at + 2];
      final minutes = toc[at + 5];
      final seconds = toc[at + 6];
      final frames = toc[at + 7];
      entries.add((
        number: number,
        // Control is the low nibble of the second byte here.
        control: toc[at + 1] & 0x0f,
        lba: (minutes * 60 + seconds) * framesPerSecond + frames - leadInFrames,
      ));
    }
    return entries.length < 2 ? null : entries;
  }

  @override
  AudioToc? toc() {
    final raw = _rawToc();
    return raw == null ? null : tocFrom(raw);
  }

  /// The audio table of contents in the bytes `IOCTL_CDROM_READ_TOC` gives,
  /// or null when they hold no audio track.
  @visibleForTesting
  static AudioToc? tocFrom(Uint8List raw) {
    final entries = _entries(raw);
    if (entries == null) return null;
    final end = entries.where((e) => e.number == _leadOut).firstOrNull;
    final tracks = [
      for (final e in entries)
        if (e.number != _leadOut && e.control & _dataTrack == 0)
          AudioTocTrack(number: e.number, startFrame: e.lba),
    ];
    if (end == null || tracks.isEmpty) return null;
    return AudioToc(tracks: tracks, leadOutFrame: end.lba);
  }

  @override
  CdText? text() {
    const size = 4 + 2048 * CdText.packSize;
    final request = calloc<Uint8>(4);
    final out = calloc<Uint8>(size);
    final returned = calloc<Uint32>();
    try {
      request[0] = _cdTextFormat;
      if (!_control(
        _readTocEx,
        request.cast(),
        4,
        out.cast(),
        size,
        returned,
      )) {
        return null;
      }
      final length = (out[0] << 8) | out[1];
      final packs = (length - 2).clamp(0, size - 4);
      if (packs < CdText.packSize) return null;
      final text = CdText.parse(
        Uint8List.fromList(out.asTypedList(size).sublist(4, 4 + packs)),
      );
      return text.isEmpty ? null : text;
    } finally {
      calloc.free(request);
      calloc.free(out);
      calloc.free(returned);
    }
  }

  @override
  Uint8List readAudio(int first, int count) {
    final request = calloc<Uint8>(16);
    final out = calloc<Uint8>(count * audioSectorBytes);
    final returned = calloc<Uint32>();
    try {
      // The offset is counted in 2048-byte sectors, whatever the mode.
      request.cast<Int64>()[0] = first * 2048;
      request.cast<Uint32>()[2] = count;
      request.cast<Uint32>()[3] = _cdDaMode;
      if (!_control(
        _rawRead,
        request.cast(),
        16,
        out.cast(),
        count * audioSectorBytes,
        returned,
      )) {
        throw DiscReadException("The drive could not read sector $first");
      }
      return Uint8List.fromList(out.asTypedList(count * audioSectorBytes));
    } finally {
      calloc.free(request);
      calloc.free(out);
      calloc.free(returned);
    }
  }

  @override
  void close() => _closeHandle(_handle);
}
