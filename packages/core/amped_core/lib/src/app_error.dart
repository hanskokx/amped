import "dart:async";
import "dart:io";

import "package:arcane_framework/arcane_framework.dart";

/// Why an API call failed, as a value. An API returns it in a `Result`
/// instead of throwing, so nothing above the API has to catch exceptions to
/// find out what went wrong.
///
/// An API that needs more than these can declare its own sealed error type;
/// these cover what every API can run into.
sealed class AppError {
  /// Describes the failure in [message], with the [cause] it came from.
  const AppError(this.message, {this.cause});

  /// What happened, for the log. Not a message for the user.
  final String message;

  /// The exception this error was made from, if any.
  final Object? cause;
}

/// The server could not be reached, or did not answer in time.
class NetworkError extends AppError {
  /// A failed connection, described in [message].
  const NetworkError(super.message, {super.cause});
}

/// The server refused the sign-in or the token.
class AuthError extends AppError {
  /// A refused sign-in, described in [message].
  const AuthError(super.message, {super.cause});
}

/// What was asked for is not there.
class NotFoundError extends AppError {
  /// Something missing, named in [message].
  const NotFoundError(super.message, {super.cause});
}

/// The caller stopped the work before it finished.
class CancelledError extends AppError {
  /// Work that was stopped, described in [message].
  const CancelledError(super.message, {super.cause});
}

/// Anything else that went wrong.
class UnexpectedError extends AppError {
  /// Any other failure, described in [message].
  const UnexpectedError(super.message, {super.cause});
}

/// Where exceptions end: each method runs a body, returns what it gives as a
/// `Result`, and logs an exception it catches. Errors (bugs) are not caught.
///
/// `module` and `method` name the caller in the log, as the class and the
/// method that make the call. The message is constant, and the exception and
/// its stack trace go with it, as a warning, or for a [CancelledError] as
/// debug. A caller does not log the failure again; what it knows that is
/// needed to diagnose it goes in `metadata`, logged beside the exception under
/// any key but `error`. A bug report is public: a path, an address or the name
/// of anything of the user's goes under one of the keys that `ReportRedactor`
/// (`amped_logging`) replaces whole, a skin's under `skin`, and a track's title
/// nowhere. A URL is passed through `Redaction.redact` (`amped_logging`)
/// first.
abstract final class Guard {
  /// Runs [body], with an [AppError] for any exception it throws.
  ///
  /// [map] sees the exception first, so an API can turn its own exception
  /// types into the matching error. When it returns null, sockets, TLS
  /// failures, HTTP errors and timeouts are a [NetworkError], anything else an
  /// [UnexpectedError].
  static FutureResult<T, AppError> run<T>(
    Future<T> Function() body, {
    required String module,
    required String method,
    AppError? Function(Exception exception)? map,
    Map<String, String>? metadata,
  }) => typed(
    body,
    map: (exception) => _classify(exception, map),
    module: module,
    method: method,
    metadata: metadata,
  );

  /// [run] for a [body] that is done when it returns.
  static Result<T, AppError> sync<T>(
    T Function() body, {
    required String module,
    required String method,
    AppError? Function(Exception exception)? map,
    Map<String, String>? metadata,
  }) {
    try {
      return Result.ok(body());
    } on Exception catch (exception, stackTrace) {
      final AppError error = _classify(exception, map);
      _log(exception, stackTrace, error, module, method, metadata);
      return Result.error(error);
    }
  }

  /// [run] for an API with its own error type: [map] turns every exception
  /// into an [E].
  static FutureResult<T, E> typed<T, E extends Object>(
    Future<T> Function() body, {
    required E Function(Exception exception) map,
    required String module,
    required String method,
    Map<String, String>? metadata,
  }) async {
    try {
      return Result.ok(await body());
    } on Exception catch (exception, stackTrace) {
      final E error = map(exception);
      _log(exception, stackTrace, error, module, method, metadata);
      return Result.error(error);
    }
  }

  static AppError _classify(
    Exception exception,
    AppError? Function(Exception exception)? map,
  ) =>
      map?.call(exception) ??
      switch (exception) {
        SocketException() ||
        HandshakeException() ||
        HttpException() ||
        TimeoutException() => NetworkError("$exception", cause: exception),
        _ => UnexpectedError("$exception", cause: exception),
      };

  static void _log(
    Exception exception,
    StackTrace stackTrace,
    Object error,
    String module,
    String method,
    Map<String, String>? metadata,
  ) => Arcane.log(
    "A call failed",
    module: module,
    method: method,
    level: error is CancelledError ? Level.debug : Level.warning,
    stackTrace: stackTrace,
    metadata: {...?metadata, "error": "$exception"},
    skipAutodetection: true,
  );
}
