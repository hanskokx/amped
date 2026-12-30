import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:arcane_framework/arcane_framework.dart";

import "log_entry.dart";
import "log_file.dart";

/// Writes every log event to a [LogFile], which outlives a crash. It does not
/// mask anything itself: register [redactingInterceptor] so events arrive
/// masked.
///
/// Logging never breaks the app. Once a line can't be written, as when the
/// disk is full, nothing more goes to the file, and nothing says so: a log
/// line about it would come back here.
class FileLog extends LoggingInterface {
  FileLog._(this._file, this._now);

  /// Starts a new run of [writer] in [directory], as [LogFile.open] does, or
  /// says why the folder can't be written. [now] is the time of an event that
  /// arrives without a `timestamp`.
  static Result<FileLog, AppError> open(
    Directory directory, {
    required String writer,
    DateTime Function() now = DateTime.now,
  }) => Guard.sync(
    () => FileLog._(LogFile.open(directory, writer: writer), now),
    module: "FileLog",
    method: "open",
  );

  /// Null once the log has stopped.
  LogFile? _file;

  final DateTime Function() _now;

  /// Notes that the run may end here: if it does, it did not crash.
  void markClean() => _attempt((file) => file.markClean());

  /// Takes back [markClean], for an app that goes on after all.
  void markRunning() => _attempt((file) => file.markRunning());

  /// Writes [entry], unless the log has stopped.
  void add(LogEntry entry) => _attempt((file) => file.add(entry));

  /// Stops the log and lets go of its file.
  void close() {
    final LogFile? file = _file;
    _file = null;
    try {
      file?.close();
    } on FileSystemException {
      // It is not used again either way.
    }
  }

  @override
  void log(
    String message, {
    Map<String, Object?>? metadata,
    Level? level,
    StackTrace? stackTrace,
    Object? extra,
  }) => _attempt((file) {
    final Map<String, Object?> rest = {...?metadata};
    final DateTime? time = DateTime.tryParse("${rest["timestamp"]}");
    if (time != null) rest.remove("timestamp");
    if (extra != null) {
      rest[rest["error"] == null ? "error" : "extra"] = extra;
    }
    file.add(
      LogEntry(
        time: time ?? _now(),
        level: (level ?? Level.debug).name,
        message: message,
        metadata: rest,
        stackTrace: stackTrace?.toString(),
      ),
    );
  });

  void _attempt(void Function(LogFile file) write) {
    final LogFile? file = _file;
    if (file == null) return;
    try {
      write(file);
    } on FileSystemException {
      close();
    } on Object {
      // Metadata that has no text. The next line may be fine.
    }
  }
}
