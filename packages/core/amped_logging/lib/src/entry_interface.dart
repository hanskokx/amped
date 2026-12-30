import "package:arcane_framework/arcane_framework.dart";

import "log_entry.dart";

/// A log that keeps each event as a [LogEntry].
abstract class EntryInterface extends LoggingInterface {
  /// A log that takes the time of an event without one from [_now].
  EntryInterface({required this._now});

  final DateTime Function() _now;

  /// Keeps [entry].
  void add(LogEntry entry);

  /// Adds the event as an entry. Its time is the `timestamp` in [metadata], or
  /// else now, and [extra] goes in the metadata, as the `error` unless there is
  /// one.
  @override
  void log(
    String message, {
    Map<String, Object?>? metadata,
    Level? level,
    StackTrace? stackTrace,
    Object? extra,
  }) {
    final Map<String, Object?> rest = {...?metadata};
    final DateTime? time = DateTime.tryParse("${rest["timestamp"]}");
    if (time != null) rest.remove("timestamp");
    if (extra != null) {
      rest[rest["error"] == null ? "error" : "extra"] = extra;
    }
    add(
      LogEntry(
        time: time ?? _now(),
        level: (level ?? Level.debug).name,
        message: message,
        metadata: rest,
        stackTrace: stackTrace?.toString(),
      ),
    );
  }
}
