import "package:flutter/foundation.dart";

import "inserted_disc.dart";
import "mac_disc_monitor.dart";

/// Knows which discs are in the drives, and tells when that changes.
abstract class DiscMonitor implements ValueListenable<List<InsertedDisc>> {
  /// The monitor of this platform, or null where Amped does not read discs
  /// yet (only macOS does).
  static DiscMonitor? forPlatform() =>
      defaultTargetPlatform == TargetPlatform.macOS && !kIsWeb
      ? MacDiscMonitor()
      : null;

  /// Looks for discs now and then at intervals, until [dispose]d.
  void start();

  /// Looks for discs now.
  Future<void> refresh();

  void dispose();
}
