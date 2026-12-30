import "dart:async";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:arcane_framework/arcane_framework.dart";
import "package:bloc/bloc.dart";
import "package:flutter/foundation.dart";

import "console_interface.dart";
import "file_log.dart";
import "log_claim.dart";
import "log_file.dart";
import "log_report.dart";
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

  /// The log file, once [openFile] has opened one.
  static FileLog? _file;

  /// The folder [_file] is in, which also holds the run before.
  static Directory? _folder;

  /// Also writes every event to a file in [directory] that outlives a crash,
  /// from those that [recent] already holds on. It starts a new run of
  /// [writer], which is `app` for the app and `background` for a refresh that
  /// the system starts: see [LogFile.open]. A file opened earlier is closed.
  ///
  /// The app goes on without the file when it can't be opened, and the log says
  /// why. That is so too while another engine or another process has it open.
  static Future<void> openFile(
    Directory directory, {
    required String writer,
  }) async {
    final bool claimed = await LogClaim.take(writer);
    // Nothing waits from here on, so no event is missed and no second call
    // comes between.
    if (_file case final FileLog earlier) {
      earlier.close();
      unawaited(Arcane.logger.unregisterInterface(earlier));
    }
    _file = null;
    _folder = null;
    if (!claimed) {
      Arcane.log(
        "Another engine has the log file open",
        metadata: {"writer": writer},
        level: Level.warning,
        module: "AppLogging",
        method: "openFile",
      );
      return;
    }
    final Result<FileLog, AppError> opened = FileLog.open(
      directory,
      writer: writer,
    );
    if (opened.isFailure) return;
    final FileLog file = opened.value;
    recent.entries.forEach(file.add);
    unawaited(Arcane.logger.registerInterface(file));
    _file = file;
    _folder = directory;
  }

  /// Notes in the log file that the app may end here: if it does, it did not
  /// crash. Called right before every exit, and when a phone's app goes out of
  /// sight, where the system may end it.
  static void markClean() => _file?.markClean();

  /// Takes back [markClean], for an app that goes on after all.
  static void markRunning() => _file?.markRunning();

  /// The text of a bug report that says [environment], what the run before
  /// logged, if there is a log file, and what this one did. Private things are
  /// taken out of what was logged: see [LogReport.build].
  static String report({required String environment}) => LogReport.build(
    environment: environment,
    current: recent.entries,
    previous: switch (_folder) {
      final Directory folder => LogFile.previousRun(folder, writer: "app"),
      null => null,
    },
  );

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
