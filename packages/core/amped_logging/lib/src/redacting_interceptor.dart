import "package:arcane_framework/arcane_framework.dart";

import "redact.dart";

/// Masks every token and secret in a log event (message, metadata at any
/// depth, error) before any interface sees it. Registered globally by
/// `AppLogging.init`, so the console, the DevTools buffer and anything
/// added later only ever get masked text.
class RedactingInterceptor implements LogInterceptor {
  /// An interceptor to add to `Arcane.logger.interceptors`.
  const RedactingInterceptor();

  @override
  LogEvent? call(LogEvent event, {required LogInterceptorContext context}) {
    final Map<String, Object?>? metadata = event.metadata;
    return event.copyWith(
      message: Redaction.redact(event.message),
      metadata: metadata == null ? null : _clean(metadata),
      extra: event.extra == null ? null : Redaction.redactError(event.extra),
    );
  }

  static Map<String, Object?> _clean(Map<Object?, Object?> map) => {
    for (final MapEntry<Object?, Object?> entry in map.entries)
      "${entry.key}": _cleanValue(entry.value),
  };

  static Object? _cleanValue(Object? value) => switch (value) {
    null || num() || bool() => value,
    String() => Redaction.redact(value),
    Map<Object?, Object?>() => _clean(value),
    Iterable<Object?>() => [
      for (final Object? item in value) _cleanValue(item),
    ],
    _ => Redaction.redactError(value),
  };
}
