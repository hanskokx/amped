import "dart:convert";

import "package:arcane_framework/arcane_framework.dart";
import "package:flutter/foundation.dart";
import "package:logger/logger.dart" as l;

/// Writes log events to the console through `logger`. It does not mask
/// anything itself: register [redactingInterceptor] so events arrive masked.
class ConsoleInterface extends LoggingInterface {
  /// A console that writes each line to [output], or to the console, and skips
  /// events below [minimumLevel].
  ConsoleInterface({
    this.output,
    this.minimumLevel = Level.debug,
    this.writesInRelease = false,
  }) : _logger = l.Logger(
         filter: writesInRelease ? l.ProductionFilter() : null,
         level: _toLoggerLevel(minimumLevel),
         output: output == null ? null : _Output(output),
         printer: l.PrettyPrinter(
           methodCount: 0,
           errorMethodCount: 8,
           colors:
               output == null && defaultTargetPlatform != TargetPlatform.iOS,
         ),
       );

  /// Where a finished log goes; null is the console.
  final void Function(String text)? output;

  /// The lowest level that is written.
  final Level minimumLevel;

  /// Whether a release build writes too; otherwise only a debug build does.
  final bool writesInRelease;

  final l.Logger _logger;

  static l.Level _toLoggerLevel(Level level) => l.Level.values.firstWhere(
    (value) => value.name == level.name,
    orElse: () => l.Level.debug,
  );

  /// What [log] writes for [message] and [metadata].
  static String format(String message, Map<String, Object?>? metadata) {
    final Map<String, Object?> rest = {...?metadata}
      ..remove("module")
      ..remove("method")
      ..remove("filenameAndLineNumber");
    final String prefix = [
      if (metadata?["module"] != null) "[${metadata!["module"]}]",
      if (metadata?["method"] != null) "[${metadata!["method"]}]",
    ].join();
    var text = prefix.isEmpty ? message : "$prefix $message";
    if (rest.isNotEmpty) {
      text +=
          "\n\n${const JsonEncoder.withIndent("  ", _encode).convert(rest)}";
    }
    return text;
  }

  static Object? _encode(Object? value) => "$value";

  @override
  void log(
    String message, {
    Map<String, Object?>? metadata,
    Level? level,
    StackTrace? stackTrace,
    Object? extra,
  }) {
    _logger.log(
      _toLoggerLevel(level ?? Level.debug),
      format(message, metadata),
      error: metadata?["error"] ?? extra,
      stackTrace: stackTrace,
    );
  }
}

class _Output extends l.LogOutput {
  _Output(this.write);

  final void Function(String text) write;

  @override
  void output(l.OutputEvent event) => write(event.lines.join("\n"));
}
