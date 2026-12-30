import "dart:io";

import "package:arcane_framework/arcane_framework.dart";

import "entry_interface.dart";
import "log_entry.dart";
import "memory_interface.dart";

/// Writes log events to `amped.log` in [folder], so they can be copied off a
/// device when the app can't be used. A full file becomes `amped.1.log`,
/// which the next full one replaces. It does not mask anything itself:
/// register [redactingInterceptor] so events arrive masked.
class FileInterface extends EntryInterface {
  /// Writes events from [minimumLevel] up, to files of about [maxBytes].
  FileInterface(
    this.folder, {
    this.maxBytes = 512 * 1024,
    this.minimumLevel = Level.info,
  });

  final Directory folder;
  final int maxBytes;
  final Level minimumLevel;

  @override
  void add(LogEntry entry) {
    if (Level.values.byName(entry.level).index < minimumLevel.index) return;
    try {
      final file = File("${folder.path}/amped.log");
      if (file.existsSync() && file.lengthSync() >= maxBytes) {
        file.renameSync("${folder.path}/amped.1.log");
      }
      // Written before going on: a stuck app may never get to a later one.
      file.writeAsStringSync(
        "${MemoryInterface.format(entry)}\n",
        mode: FileMode.append,
        flush: true,
      );
    } on FileSystemException {
      // Logging must not break the app, and this is the log.
    }
  }
}
