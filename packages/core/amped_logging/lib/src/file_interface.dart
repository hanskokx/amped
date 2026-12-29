import "dart:io";

import "package:arcane_framework/arcane_framework.dart";

import "memory_interface.dart";

/// Writes log events to `amped.log` in [folder], so they can be copied off a
/// device when the app can't be used. A full file becomes `amped.1.log`,
/// which the next full one replaces. It does not mask anything itself:
/// register [redactingInterceptor] so events arrive masked.
class FileInterface extends LoggingInterface {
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
  void log(
    String message, {
    Map<String, Object?>? metadata,
    Level? level,
    StackTrace? stackTrace,
    Object? extra,
  }) {
    if ((level ?? Level.debug).index < minimumLevel.index) return;
    final String entry = MemoryInterface.entry(
      message,
      metadata: metadata,
      level: level,
      stackTrace: stackTrace,
      extra: extra,
    );
    try {
      final file = File("${folder.path}/amped.log");
      if (file.existsSync() && file.lengthSync() >= maxBytes) {
        file.renameSync("${folder.path}/amped.1.log");
      }
      // Written before going on: a stuck app may never get to a later one.
      file.writeAsStringSync(
        "$entry\n",
        mode: FileMode.append,
        flush: true,
      );
    } on FileSystemException {
      // Logging must not break the app, and this is the log.
    }
  }
}
