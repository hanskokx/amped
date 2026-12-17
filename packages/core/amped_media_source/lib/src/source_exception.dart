import "source_failure.dart";

/// What every source type throws when it cannot go on: the server's own
/// words as [SourceException.new], or a [SourceProblem] the app found itself
/// as [SourceException.problem].
class SourceException implements Exception {
  const SourceException(String this._text)
    : _problem = null,
      _subject = null,
      _status = null,
      _reason = null,
      _path = null;

  const SourceException.problem(
    SourceProblem this._problem, {
    this._subject,
    this._status,
    this._reason,
    this._path,
  }) : _text = null;

  /// An exception for a [failure] that was made elsewhere.
  SourceException.from(SourceFailure failure)
    : _text = failure.text,
      _problem = failure.problem,
      _subject = failure.subject,
      _status = failure.status,
      _reason = failure.reason,
      _path = failure.path;

  final String? _text;
  final SourceProblem? _problem;
  final String? _subject;
  final int? _status;
  final String? _reason;
  final String? _path;

  /// What went wrong, for a screen to word.
  SourceFailure get failure {
    final problem = _problem;
    return problem == null
        ? SourceFailure.text(_text ?? "")
        : SourceFailure.problem(
            problem,
            subject: _subject,
            status: _status,
            reason: _reason,
            path: _path,
          );
  }

  /// What went wrong in English, for the log.
  String get message => failure.english;

  @override
  String toString() => "SourceException: $message";
}

/// The failure in [error]: its own words for a [SourceException], and what
/// `toString` says for anything else.
SourceFailure sourceFailureOf(Object error) =>
    error is SourceException ? error.failure : SourceFailure.text("$error");
