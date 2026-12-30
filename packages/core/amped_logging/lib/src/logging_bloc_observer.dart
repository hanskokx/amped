import "package:arcane_framework/arcane_framework.dart";
import "package:bloc/bloc.dart";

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

  /// Logs a change to another type of state only: a Bloc may emit the same
  /// type many times a second to report progress.
  @override
  void onChange(BlocBase<dynamic> bloc, Change<dynamic> change) {
    super.onChange(bloc, change);
    final Type from = change.currentState.runtimeType;
    final Type to = change.nextState.runtimeType;
    if (from == to) return;
    Arcane.log(
      "A Bloc changed state",
      level: Level.debug,
      module: "LoggingBlocObserver",
      method: "onChange",
      metadata: {"bloc": "${bloc.runtimeType}", "from": "$from", "to": "$to"},
      skipAutodetection: true,
    );
  }

  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    Arcane.log(
      "A Bloc failed",
      level: Level.error,
      module: "LoggingBlocObserver",
      method: "onError",
      metadata: {"bloc": "${bloc.runtimeType}", "error": redactError(error)},
      stackTrace: stackTrace,
      skipAutodetection: true,
    );
    super.onError(bloc, error, stackTrace);
  }
}
