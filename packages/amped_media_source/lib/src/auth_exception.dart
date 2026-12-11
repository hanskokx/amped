import "source_exception.dart";

/// The server did not accept the sign-in (or needs one).
class RemoteAuthException extends SourceException {
  const RemoteAuthException(super.message);

  const RemoteAuthException.problem(
    super.problem, {
    super.subject,
    super.status,
  }) : super.problem();

  RemoteAuthException.from(super.failure) : super.from();
}
