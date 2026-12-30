import "package:arcane_framework/arcane_framework.dart";
import "package:bloc/bloc.dart";
import "package:dart_mappable/dart_mappable.dart";

import "continuous_event.dart";
import "redact.dart";

/// Logs what every Bloc and Cubit does, by type name. Events and states are
/// never printed, as they may hold passwords; handlers log the values that
/// matter.
class LoggingBlocObserver extends BlocObserver {
  /// Creates the observer that `AppLogging.init` sets as [Bloc.observer].
  const LoggingBlocObserver();

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    if (event is ContinuousEvent) return;
    Arcane.log(
      "A Bloc received an event",
      level: Level.info,
      module: "LoggingBlocObserver",
      method: "onEvent",
      metadata: {
        "bloc": "${bloc.runtimeType}",
        "event": "${event.runtimeType}",
      },
      skipAutodetection: true,
    );
  }

  /// Logs a change of the state's type, or else which of its flags and enums
  /// changed and which of its fields became set or unset. A change of other
  /// values only, such as progress, is not logged.
  @override
  void onChange(BlocBase<dynamic> bloc, Change<dynamic> change) {
    super.onChange(bloc, change);
    final Object? before = change.currentState;
    final Object? after = change.nextState;
    final Map<String, String> what;
    if (before.runtimeType != after.runtimeType) {
      what = {
        "from": "${before.runtimeType}",
        "to": "${after.runtimeType}",
      };
    } else {
      final String changes = _changes(before!, after!);
      if (changes.isEmpty) return;
      what = {"changes": changes};
    }
    Arcane.log(
      "A Bloc changed state",
      level: Level.debug,
      module: "LoggingBlocObserver",
      method: "onChange",
      metadata: {"bloc": "${bloc.runtimeType}", ...what},
      skipAutodetection: true,
    );
  }

  /// The fields that differ between two states of one mappable class, as far as
  /// [_shown] tells them apart. The mapper is there by the first change: a Bloc
  /// compares the states before reporting it, which registers the mapper.
  static String _changes(Object before, Object after) {
    final mapper = MapperContainer.globals.get<Object>(before.runtimeType);
    if (mapper is! InterfaceMapperBase<Object>) return "";
    return [
      for (final field in mapper.fields.values)
        if (field.mode != FieldMode.param)
          if ((_shown(field.get(before)), _shown(field.get(after)))
              case (final from, final to) when from != to)
            "${field.name}: $from→$to",
    ].join(", ");
  }

  /// All that is logged of a field's value, which may be a password.
  static String _shown(Object? value) => switch (value) {
    null => "none",
    bool() => "$value",
    Enum() => value.name,
    _ => "set",
  };

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    Arcane.log(
      "A Bloc failed",
      level: Level.error,
      module: "LoggingBlocObserver",
      method: "onError",
      metadata: {
        "bloc": "${bloc.runtimeType}",
        "error": Redaction.redactError(error),
      },
      stackTrace: stackTrace,
      skipAutodetection: true,
    );
    super.onError(bloc, error, stackTrace);
  }
}
