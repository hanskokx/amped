import "package:flutter/foundation.dart";

import "inserted_disc.dart";
import "linux_cd.dart";
import "mac_disc_monitor.dart";
import "windows_cd.dart";

/// Knows which discs are in the drives, and tells when that changes.
abstract class DiscMonitor implements ValueListenable<List<InsertedDisc>> {
  /// The monitor of this platform, or null where Amped does not read discs
  /// (macOS, Linux and Windows do).
  static DiscMonitor? forPlatform() {
    if (kIsWeb) return null;
    return switch (defaultTargetPlatform) {
      TargetPlatform.macOS => MacDiscMonitor(),
      TargetPlatform.linux => LinuxDiscMonitor(),
      TargetPlatform.windows => WindowsDiscMonitor(),
      _ => null,
    };
  }

  /// Looks for discs now and then at intervals, until [dispose]d.
  void start();

  /// Looks for discs now.
  Future<void> refresh();

  void dispose();
}
