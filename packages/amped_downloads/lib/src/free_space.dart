import "dart:typed_data";
import "dart:ffi";
import "dart:io";

import "package:ffi/ffi.dart";

typedef _StatNative = Int32 Function(Pointer<Utf8>, Pointer<Uint8>);
typedef _Stat = int Function(Pointer<Utf8>, Pointer<Uint8>);

/// The bytes free on the disk that holds [path], or null when this platform
/// can't say (Windows, 32-bit Android) or the call fails.
///
/// Reads `statfs` on macOS and iOS and `statvfs` on Linux and Android through
/// the C library, so no plugin is needed. The numbers are what an app may
/// still write, not what the system could free by clearing caches.
/// (The buffer is far larger than the structs: macOS's `statfs` is over 2 KB.)
int? freeBytesOn(String path) {
  if (!(Platform.isMacOS ||
      Platform.isIOS ||
      Platform.isLinux ||
      Platform.isAndroid)) {
    return null;
  }
  final apple = Platform.isMacOS || Platform.isIOS;
  if (!apple && sizeOf<IntPtr>() != 8) return null;
  final buffer = calloc<Uint8>(4096);
  final name = path.toNativeUtf8();
  try {
    final stat = DynamicLibrary.process().lookupFunction<_StatNative, _Stat>(
      apple ? "statfs" : "statvfs",
    );
    if (stat(name, buffer) != 0) return null;
    final data = buffer.asTypedList(4096).buffer.asByteData();
    if (apple) {
      // f_bsize (u32 at 0), f_blocks (u64 at 8), f_bfree (16), f_bavail (24).
      return data.getUint32(0, Endian.host) * data.getUint64(24, Endian.host);
    }
    // f_bsize (u64 at 0), f_frsize (8), f_blocks (16), f_bfree (24),
    // f_bavail (32).
    return data.getUint64(8, Endian.host) * data.getUint64(32, Endian.host);
  } on Object {
    return null;
  } finally {
    calloc.free(buffer);
    calloc.free(name);
  }
}
