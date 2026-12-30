import "dart:io";

import "package:arcane_framework/arcane_framework.dart";
import "package:bloc/bloc.dart";
import "package:flutter/foundation.dart";

import "console_interface.dart";
import "file_interface.dart";
import "logging_bloc_observer.dart";
import "memory_interface.dart";
import "redacting_interceptor.dart";

/// Configures Arcane's logger for Amped. Messages are logged with
/// [Arcane.log]; this only sets where they go.
abstract class AppLogging {
  /// The latest log events, masked, for a bug report.
  static final MemoryInterface recent = MemoryInterface();

  /// Registers the console and [redactingInterceptor], which masks tokens and
  /// secrets in every event, and routes `debugPrint`, framework errors and
  /// unhandled errors through [Arcane.log] so what Flutter itself reports is
  /// masked and kept too. Amped code never calls `debugPrint`. A release
  /// build's console takes warnings and errors only. Every Bloc is logged by a
  /// [LoggingBlocObserver].
  static Future<void> init() async {
    Arcane.logger.reset();
    Arcane.logger.interceptors.add(redactingInterceptor);
    await Arcane.logger.registerInterface(
      ConsoleInterface(
        minimumLevel: kReleaseMode ? Level.warning : Level.debug,
      ),
    );
    recent.clear();
    await Arcane.logger.registerInterface(recent);
    _routeDebugPrint();
    _routeFrameworkErrors();
    Bloc.observer = const LoggingBlocObserver();
  }

  /// Also writes events from info up to a file in [folder]: see
  /// [FileInterface].
  static Future<void> keepFile(Directory folder) async {
    await folder.create(recursive: true);
    await Arcane.logger.registerInterface(FileInterface(folder));
  }

  static void _routeFrameworkErrors() {
    final present = FlutterError.onError;
    FlutterError.onError = (details) {
      Arcane.log(
        "Framework error",
        level: details.silent ? Level.debug : Level.error,
        module: "Flutter",
        skipAutodetection: true,
        metadata: {"error": details.exceptionAsString()},
        stackTrace: details.stack,
      );
      present?.call(details);
    };
  }

  static void _routeDebugPrint() {
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) {
        Arcane.log(message, module: "Flutter", skipAutodetection: true);
      }
    };
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      Arcane.log(
        "Unhandled error",
        level: Level.error,
        module: "Flutter",
        skipAutodetection: true,
        metadata: {"error": "$error"},
        stackTrace: stack,
      );
      return true;
    };
  }
}
