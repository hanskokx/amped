import "dart:collection";

import "package:flutter/foundation.dart";

import "console_interface.dart";
import "entry_interface.dart";
import "log_entry.dart";

/// Keeps the latest log events in memory, to attach to a bug report. Register
/// [RedactingInterceptor] too, so events arrive masked.
class MemoryInterface extends EntryInterface {
  /// Keeps up to [maxCharacters] of text; the oldest events go first. An event
  /// without a time gets it from [now].
  MemoryInterface({required super.now, this.maxCharacters = 200000});

  /// The most characters all events take, as lines of JSON. The newest event
  /// stays even when it takes more.
  final int maxCharacters;

  final Queue<({LogEntry entry, int size})> _events = Queue();
  int _size = 0;

  /// The events kept, oldest first, each with its long texts cut.
  List<LogEntry> get entries => [for (final event in _events) event.entry];

  /// The events kept as text, oldest first, one after another.
  @visibleForTesting
  String get text => entries.map(format).join("\n");

  /// Forgets everything.
  void clear() {
    _events.clear();
    _size = 0;
  }

  /// [entry] as text to read: when it was, how bad and what it says.
  static String format(LogEntry entry) => [
    entry.time.toIso8601String(),
    entry.level.toUpperCase(),
    ConsoleInterface.format(entry.message, entry.metadata),
    ?entry.stackTrace,
  ].join("\n");

  @override
  void add(LogEntry entry) {
    final LogEntry kept = entry.cut(LogEntry.maxLength);
    final int size = kept.toJsonLine().length;
    _events.addLast((entry: kept, size: size));
    _size += size;
    while (_size > maxCharacters && _events.length > 1) {
      _size -= _events.removeFirst().size;
    }
  }
}
