import "dart:io";

import "package:amped_logging/amped_logging.dart";

/// Playlist files that can't be read. They are kept for the user, out of the
/// way of the ones the app writes.
abstract final class UnreadableList {
  /// Renames [list], such as `Amped.m3u8`, to `Amped.unreadable.m3u8`, or to
  /// `Amped.unreadable-2.m3u8` and so on when there is one. Does nothing when
  /// it is not there.
  static Future<void> setAside(File list) async {
    if (!await list.exists()) return;

    final int dot = list.path.lastIndexOf(".");
    final String name = "${list.path.substring(0, dot)}.unreadable";
    final String extension = list.path.substring(dot);
    File kept = File("$name$extension");
    for (int i = 2; await kept.exists(); i++) {
      kept = File("$name-$i$extension");
    }
    await list.rename(kept.path);
    Arcane.log(
      "Kept a playlist that could not be read under another name",
      level: Level.debug,
      module: "UnreadableList",
      method: "setAside",
    );
  }
}
