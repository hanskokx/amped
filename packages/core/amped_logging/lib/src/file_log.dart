import "dart:io";

import "package:amped_core/amped_core.dart";

import "entry_interface.dart";
import "log_claim.dart";
import "log_entry.dart";
import "log_file.dart";

/// Writes every log event to a [LogFile], which outlives a crash. It does not
/// mask anything itself: register [RedactingInterceptor] so events arrive
/// masked.
///
/// Logging never breaks the app. Once a line can't be written, as when the
/// disk is full, nothing more goes to the file, and nothing says so: a log
/// line about it would come back here.
class FileLog extends EntryInterface {
  FileLog._(this._claim, this._file, {required super.now});

  /// Starts a new run of [writer] in [directory], as [LogFile.open] does, or
  /// says why it can't: the folder can't be written, or another process has the
  /// log of [writer] open. One that this process has open already, in this engine
  /// or in another, stops once the new one is open: see [LogClaim]. It goes on
  /// when the new one can't be opened. An event without a time gets it from
  /// [now].
  static Result<FileLog, AppError> open(
    Directory directory, {
    required String writer,
    required DateTime Function() now,
  }) => Guard.sync(
    () {
      final LogFile file = LogFile.open(directory, writer: writer);
      return FileLog._(LogClaim.take(writer), file, now: now);
    },
    module: "FileLog",
    method: "open",
  );

  /// Says whether a later log of the same writer has taken over.
  final LogClaim _claim;

  /// Null once the log has stopped.
  LogFile? _file;

  /// Notes that the run may end here: if it does, it did not crash.
  void markClean() => _attempt((file) => file.markClean());

  /// Takes back [markClean], for an app that goes on after all.
  void markRunning() => _attempt((file) => file.markRunning());

  /// Writes [entry], unless the log has stopped.
  @override
  void add(LogEntry entry) => _attempt((file) => file.add(entry));

  /// Stops the log and lets go of its file.
  void close() {
    final LogFile? file = _file;
    _file = null;
    try {
      file?.close();
      // code-rules: allowed (the log cannot log its own failure)
    } on FileSystemException {
      // It is not used again either way.
    }
  }

  void _attempt(void Function(LogFile file) write) {
    final LogFile? file = _file;
    if (file == null) return;
    if (!_claim.isCurrent) return close();
    try {
      write(file);
      // code-rules: allowed (the log cannot log its own failure)
    } on FileSystemException {
      close();
      // code-rules: allowed (the log cannot log its own failure)
    } on Object {
      // A value whose toString throws. The next entry may be fine.
    }
  }
}
