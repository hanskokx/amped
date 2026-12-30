import "dart:io";

import "package:amped_core/amped_core.dart";

import "playlist.dart";

/// Playlists as files: the text of one, and putting it on the disk.
abstract final class PlaylistFile {
  /// The text of a playlist file that lists [entries], as the original's Save
  /// playlist writes it:
  ///
  /// * [pls]: `FileN=`, relative for what is below [folder], with `TitleN=`
  ///   and `LengthN=` for entries whose title is saved, then
  ///   `NumberOfEntries` and `Version=2` (`saveplsfn`);
  /// * otherwise an M3U: `#EXTM3U`, then each whole location, preceded by
  ///   `#EXTINF:length,title` when the title is saved (`savem3ufn`).
  ///
  /// [folder] is the one that the list is in, without the [separator] that
  /// parts folders on this system.
  static String encode(
    List<PlaylistEntry> entries, {
    required bool pls,
    required String folder,
    required String separator,
  }) => pls ? _pls(entries, "$folder$separator") : _m3u(entries);

  static String _pls(List<PlaylistEntry> entries, String prefix) {
    final StringBuffer buffer = StringBuffer("[playlist]\r\n");
    for (final (int i, PlaylistEntry entry) in entries.indexed) {
      final int n = i + 1;
      final String location = entry.location.startsWith(prefix)
          ? entry.location.substring(prefix.length)
          : entry.location;
      buffer.write("File$n=$location\r\n");
      if (entry.savesTitle) {
        buffer
          ..write("Title$n=${entry.title}\r\n")
          ..write("Length$n=${_seconds(entry)}\r\n");
      }
    }
    buffer
      ..write("NumberOfEntries=${entries.length}\r\n")
      ..write("Version=2\r\n");
    return buffer.toString();
  }

  static String _m3u(List<PlaylistEntry> entries) {
    final StringBuffer buffer = StringBuffer("#EXTM3U\n");
    for (final PlaylistEntry entry in entries) {
      if (entry.savesTitle) {
        buffer.write("#EXTINF:${_seconds(entry)},${entry.title}\n");
      }
      buffer.write("${entry.location}\n");
    }
    return buffer.toString();
  }

  /// The length of [entry] in seconds, -1 when it isn't known.
  static int _seconds(PlaylistEntry entry) => entry.duration?.inSeconds ?? -1;

  /// Puts [text] in the file at [path], or in the file that a link there
  /// points to. It is written whole to `<path>.amped-tmp` first and then takes the
  /// file's place, so a write that fails or is cut short leaves the old file
  /// as it was. A write-protected file is not replaced.
  ///
  /// The folder has to be writable, not just the file, and a file that is
  /// replaced gets the permissions of a new one. Two writes to one [path] must
  /// not overlap, as they share the temporary file.
  static FutureResult<void, AppError> write(String path, String text) =>
      Guard.run(
        () async {
          final String target = await _target(path);
          final File old = File(target);
          if (await old.exists()) {
            // A rename would replace a write-protected file: opening it
            // fails.
            await (await old.open(mode: FileMode.append)).close();
          }
          final File temporary = File("$target.amped-tmp");
          bool renamed = false;
          try {
            await temporary.writeAsString(text, flush: true);
            await temporary.rename(target);
            renamed = true;
          } finally {
            if (!renamed && await temporary.exists()) await temporary.delete();
          }
        },
        module: "PlaylistFile",
        method: "write",
      );

  /// The file to write for [path]: what it points to when it is a link, there
  /// or not, since a rename would replace the link itself.
  static Future<String> _target(String path) async {
    if (!await FileSystemEntity.isLink(path)) return path;
    final File file = File(path);
    if (await file.exists()) return file.resolveSymbolicLinks();
    final String target = await Link(path).target();
    return File(target).isAbsolute
        ? target
        : "${file.parent.path}${Platform.pathSeparator}$target";
  }
}
