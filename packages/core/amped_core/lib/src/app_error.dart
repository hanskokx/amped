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
  const AppError(this.message, {this.cause});

  /// What happened, for the log. Not a message for the user.
  final String message;

  /// The exception this error was made from, if any.
  final Object? cause;
}

/// The server could not be reached, or did not answer in time.
class NetworkError extends AppError {
  const NetworkError(super.message, {super.cause});
}

/// The server refused the sign-in or the token.
class AuthError extends AppError {
  const AuthError(super.message, {super.cause});
}

/// What was asked for is not there.
class NotFoundError extends AppError {
  const NotFoundError(super.message, {super.cause});
}

/// The caller stopped the work before it finished.
class CancelledError extends AppError {
  const CancelledError(super.message, {super.cause});
}

/// Anything else that went wrong.
class UnexpectedError extends AppError {
  const UnexpectedError(super.message, {super.cause});
}

/// Runs [body] and returns its value as a `Result`, with an [AppError] for any
/// exception it throws. This is the boundary where exceptions end.
///
/// [map] sees the exception first, so an API can turn its own exception types
/// into the matching error; when it returns null, the exception is classified
/// here: sockets, TLS failures, HTTP errors and timeouts are a [NetworkError],
/// anything else an [UnexpectedError]. Errors (bugs) are not caught.
Future<Result<T, AppError>> guard<T>(
  Future<T> Function() body, {
  AppError? Function(Exception exception)? map,
}) async {
  try {
    return Result.ok(await body());
  } on Exception catch (exception) {
    return Result.error(map?.call(exception) ?? _classify(exception));
  }
}

AppError _classify(Exception exception) => switch (exception) {
  SocketException() ||
  HandshakeException() ||
  HttpException() ||
  TimeoutException() => NetworkError("$exception", cause: exception),
  _ => UnexpectedError("$exception", cause: exception),
};
