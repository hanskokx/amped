import "dart:convert";

/// One log event as the log on disk keeps it: a line of JSON.
class LogEntry {
  /// An event that happened at [time] and says [message].
  const LogEntry({
    required this.time,
    required this.level,
    required this.message,
    this.metadata = const {},
    this.stackTrace,
  });

  /// When it happened. [parse] gives it in local time.
  final DateTime time;

  /// How bad it is: the name of a `Level`.
  final String level;

  /// What happened.
  final String message;

  /// Everything that varies, `module` and `method` included. What JSON has no
  /// form for is written as its text, and so comes back as a string.
  final Map<String, Object?> metadata;

  /// Where it happened, or null when that was not logged.
  final String? stackTrace;

  static const String _timeKey = "t";
  static const String _levelKey = "l";
  static const String _messageKey = "m";
  static const String _metadataKey = "d";
  static const String _stackTraceKey = "s";

  /// This entry on one line, without a line break at its end. Throws when
  /// [metadata] contains itself.
  String toJsonLine() => jsonEncode({
    _timeKey: time.toUtc().toIso8601String(),
    _levelKey: level,
    _messageKey: message,
    if (metadata.isNotEmpty) _metadataKey: metadata,
    _stackTraceKey: ?stackTrace,
  }, toEncodable: (value) => "$value");

  /// The entry that [toJsonLine] made [line] from, or null when [line] is
  /// something else, such as a line that was only half written.
  static LogEntry? parse(String line) {
    final Object? json;
    try {
      json = jsonDecode(line);
    } on FormatException {
      return null;
    }
    if (json case {
      _timeKey: final String time,
      _levelKey: final String level,
      _messageKey: final String message,
    }) {
      final DateTime? parsed = DateTime.tryParse(time);
      final Object metadata = json[_metadataKey] ?? const <String, Object?>{};
      final Object? stackTrace = json[_stackTraceKey];
      if (parsed != null &&
          metadata is Map<String, Object?> &&
          stackTrace is String?) {
        return LogEntry(
          time: parsed.toLocal(),
          level: level,
          message: message,
          metadata: metadata,
          stackTrace: stackTrace,
        );
      }
    }
    return null;
  }

  /// This entry with each of its texts cut to [length] characters, nested
  /// metadata included, which becomes text.
  LogEntry cut(int length) => LogEntry(
    time: time,
    level: level,
    message: _cut(message, length),
    metadata: {
      for (final MapEntry<String, Object?> entry in metadata.entries)
        _cut(entry.key, length): switch (entry.value) {
          null || num() || bool() => entry.value,
          final Object value => _cut("$value", length),
        },
    },
    stackTrace: switch (stackTrace) {
      null => null,
      final String text => _cut(text, length),
    },
  );

  static String _cut(String text, int length) =>
      text.length <= length ? text : "${text.substring(0, length)}…";
}
