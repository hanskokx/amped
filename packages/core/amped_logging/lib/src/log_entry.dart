import "dart:convert";

/// One log event as it is kept, in memory or as a line of JSON on disk.
class LogEntry {
  /// An event that happened at [time] and says [message].
  const LogEntry({
    required this.time,
    required this.level,
    required this.message,
    this.metadata = const {},
    this.stackTrace,
  });

  /// The most characters of each part that a log keeps, so that a server's
  /// whole answer does not push the other entries out.
  static const int maxLength = 32 * 1024;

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
      // code-rules: allowed (a line cut short by a crash is skipped)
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

  /// How deep [cut] follows maps and lists inside one another.
  static const int _maxDepth = 10;

  /// This entry with at most [length] characters of each part: the message,
  /// each value in [metadata] with all that is nested in it, and the stack
  /// trace. What is cut ends in "…". It looks no further into a long list, or
  /// into metadata that contains itself, than what it keeps.
  LogEntry cut(int length) => LogEntry(
    time: time,
    level: level,
    message: cutText(message, length),
    metadata: {
      for (final MapEntry<String, Object?> entry in metadata.entries)
        entry.key: _cutValue(entry.value, length, _maxDepth).$1,
    },
    stackTrace: switch (stackTrace) {
      null => null,
      final String text => cutText(text, length),
    },
  );

  /// [text], or when it is longer its first [length] characters and "…". An
  /// emoji that would be cut in two, as it counts as two, is left out.
  static String cutText(String text, int length) {
    if (text.length <= length) return text;
    final bool splits = length > 0 && _isFirstHalf(text.codeUnitAt(length - 1));
    return "${text.substring(0, splits ? length - 1 : length)}…";
  }

  /// Whether [unit] is the first of the two that make one character.
  static bool _isFirstHalf(int unit) => unit & 0xFC00 == 0xD800;

  /// [value] in at most [length] characters and [depth] levels, and how many
  /// characters are left. Each item of a map or list takes at least one.
  static (Object?, int) _cutValue(Object? value, int length, int depth) {
    switch (value) {
      case null || num() || bool():
        return (value, length - 1);
      case Map<Object?, Object?>() || Iterable<Object?>() when depth == 0:
        return ("…", length - 1);
      case Map<Object?, Object?>():
        final Map<String, Object?> kept = {};
        int left = length - 1;
        for (final MapEntry<Object?, Object?> entry in value.entries) {
          if (left <= 0) break;
          final String key = cutText("${entry.key}", left);
          final (Object? item, int rest) = _cutValue(
            entry.value,
            left - key.length,
            depth - 1,
          );
          kept[key] = item;
          left = rest;
        }
        return (kept, left);
      case Iterable<Object?>():
        final List<Object?> kept = [];
        int left = length - 1;
        for (final Object? item in value) {
          if (left <= 0) break;
          final (Object? cut, int rest) = _cutValue(item, left, depth - 1);
          kept.add(cut);
          left = rest;
        }
        return (kept, left);
      default:
        final String text = cutText("$value", length < 0 ? 0 : length);
        return (text, length - text.length - 1);
    }
  }
}
