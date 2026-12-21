import "dart:ffi";
import "dart:io";

import "package:ffi/ffi.dart";
import "package:meta/meta.dart";
import "package:path/path.dart" as p;

/// An optical disc the system has mounted: where, and what the volume is
/// called.
typedef DiscMount = ({String path, String label});

/// The optical volumes macOS has mounted: the ones `mount` says are of the
/// file systems discs use (`cd9660` and `udf`).
Future<List<DiscMount>> macOpticalMounts() async {
  final result = await Process.run("/sbin/mount", const []);
  if (result.exitCode != 0) return const [];
  return parseMacMounts(result.stdout as String);
}

/// The optical volumes in the output of macOS's `mount`.
@visibleForTesting
List<DiscMount> parseMacMounts(String output) {
  final found = <DiscMount>[];
  final line = RegExp(r"^.+ on (/.+) \((cd9660|udf)[,)]");
  for (final text in output.split("\n")) {
    final match = line.firstMatch(text);
    if (match == null) continue;
    final path = match.group(1)!;
    found.add((path: path, label: p.basename(path)));
  }
  return found;
}

/// The optical volumes Linux has mounted, from `/proc/mounts`. A desktop
/// mounts a disc in a folder named after its label.
Future<List<DiscMount>> linuxOpticalMounts() async {
  final file = File("/proc/mounts");
  if (!await file.exists()) return const [];
  return parseLinuxMounts(await file.readAsString());
}

/// The optical volumes in the text of `/proc/mounts`.
@visibleForTesting
List<DiscMount> parseLinuxMounts(String text) {
  final found = <DiscMount>[];
  for (final line in text.split("\n")) {
    final fields = line.split(" ");
    if (fields.length < 3) continue;
    if (fields[2] != "iso9660" && fields[2] != "udf") continue;
    // Spaces and the like are written as octal escapes.
    final path = fields[1].replaceAllMapped(
      RegExp(r"\\([0-7]{3})"),
      (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 8)),
    );
    found.add((path: path, label: p.basename(path)));
  }
  return found;
}

/// The CD and DVD drives of Windows that have a disc, with its label.
Future<List<DiscMount>> windowsOpticalMounts() async {
  if (!Platform.isWindows) return const [];
  final kernel = DynamicLibrary.open("kernel32.dll");
  final getLogicalDrives = kernel
      .lookupFunction<Uint32 Function(), int Function()>("GetLogicalDrives");
  final getDriveType = kernel
      .lookupFunction<
        Uint32 Function(Pointer<Utf16>),
        int Function(Pointer<Utf16>)
      >(
        "GetDriveTypeW",
      );
  final getVolumeInformation = kernel
      .lookupFunction<
        Int32 Function(
          Pointer<Utf16>,
          Pointer<Utf16>,
          Uint32,
          Pointer<Uint32>,
          Pointer<Uint32>,
          Pointer<Uint32>,
          Pointer<Utf16>,
          Uint32,
        ),
        int Function(
          Pointer<Utf16>,
          Pointer<Utf16>,
          int,
          Pointer<Uint32>,
          Pointer<Uint32>,
          Pointer<Uint32>,
          Pointer<Utf16>,
          int,
        )
      >("GetVolumeInformationW");
  const driveCdRom = 5;
  final letters = getLogicalDrives();
  final found = <DiscMount>[];
  for (var i = 0; i < 26; i++) {
    if (letters & (1 << i) == 0) continue;
    final root = "${String.fromCharCode(0x41 + i)}:\\";
    final name = root.toNativeUtf16();
    final label = calloc<Uint16>(261).cast<Utf16>();
    try {
      if (getDriveType(name) != driveCdRom) continue;
      // Fails for a drive with no disc in it.
      final ok = getVolumeInformation(
        name,
        label,
        261,
        nullptr,
        nullptr,
        nullptr,
        nullptr,
        0,
      );
      if (ok != 0) found.add((path: root, label: label.toDartString()));
    } finally {
      malloc.free(name);
      calloc.free(label);
    }
  }
  return found;
}
