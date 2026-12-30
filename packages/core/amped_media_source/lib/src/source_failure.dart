/// What went wrong that the app itself knows how to say, as opposed to what a
/// server said in its own words. A problem has no wording here beyond the
/// English the log gets; the screens give it the words of the user's language.
enum SourceProblem {
  /// The address answered, but not as a [SourceFailure.subject] server would.
  notAServer,

  /// Nothing came back in time. [SourceFailure.subject] names who was asked,
  /// or is null for the server.
  noAnswer,

  /// The answer held no access token ([SourceFailure.subject] names the
  /// service, or null for the server).
  noAccessToken,

  /// The sign-in was refused for the client id and secret
  /// ([SourceFailure.subject] names the service, or null).
  refusedCredentials,

  /// The server refused the saved token.
  tokenRefused,

  /// The server refused the sign-in ([SourceFailure.subject] names the
  /// service, or is null).
  signInRefused,

  /// The server refused the user name or password.
  passwordRefused,

  /// The server said it had an error but not which; [SourceFailure.subject]
  /// is its code, or null.
  reportedError,

  /// The PIN of a Plex Home user was wrong.
  wrongPin,

  /// What was asked for is not on [SourceFailure.subject].
  notFound,

  /// The server has no library for podcasts, so it can't be subscribed to
  /// one. [SourceFailure.subject] names the service.
  noPodcastLibrary,

  /// The source named [SourceFailure.subject] can't be subscribed to
  /// podcasts: its server does not offer it.
  cannotSubscribe,

  /// [SourceFailure.subject] is asking for less than it is being sent.
  rateLimited,

  /// The service sent the request elsewhere more often than it should.
  tooManyRedirects,

  /// The service sent the request to a host that is not its own.
  unexpectedRedirect,

  /// The track has no stream to play.
  cannotStream,

  /// The address is not a SoundCloud profile.
  notAProfile,

  /// The address is not a feed of episodes.
  notAFeed,

  /// An episode that the server has not got ([SourceFailure.subject] is its
  /// id).
  unknownEpisode,

  /// The item is not in the Plex library.
  notInLibrary,

  /// plex.tv gave no code to sign in with.
  noSignInCode,

  /// plex.tv gave no token for the user that was picked.
  noUserToken,

  /// The user did not finish signing in before the time ran out.
  signInTookTooLong,

  /// The saved sign-in ran out, and has to be done again.
  signInExpired,

  /// The browser did not open.
  cannotOpenBrowser,

  /// The port the browser returns to ([SourceFailure.subject]) is in use.
  portInUse,

  /// The server refused the request with [SourceFailure.status] and
  /// [SourceFailure.reason], for [SourceFailure.path].
  serverAnswered,

  /// There is no password saved for the source named [SourceFailure.subject].
  noSavedPassword,

  /// The system's store of passwords can't be read or written: it is locked,
  /// or there is none.
  passwordStoreUnavailable,

  /// The source at [SourceFailure.subject] was removed meanwhile.
  sourceRemoved,

  /// The address uses a scheme ([SourceFailure.subject]) that no network
  /// share has.
  unsupportedScheme,

  /// The address ([SourceFailure.subject]) is not a file on a network share.
  notAFile,

  /// The path ([SourceFailure.subject]) is not on the share.
  fileNotFound,

  /// The share at [SourceFailure.subject] could not be connected to;
  /// [SourceFailure.reason] is what the system said.
  cannotConnect,

  /// A song of the phone's music library could not be read.
  cannotReadSong,
}

/// Why something with a source failed: the words of a server or of the
/// system, kept as they were, or a [SourceProblem] with what it is about, for
/// a screen to put into the user's language.
class SourceFailure {
  const SourceFailure.text(String this.text)
    : problem = null,
      subject = null,
      status = null,
      reason = null,
      path = null;

  const SourceFailure.problem(
    SourceProblem this.problem, {
    this.subject,
    this.status,
    this.reason,
    this.path,
  }) : text = null;

  /// What was said, when it was someone else who said it.
  final String? text;

  /// What the app knows went wrong, when it was the app that found out.
  final SourceProblem? problem;

  /// What the [problem] is about: a service, a source, an id, a port.
  final String? subject;

  final int? status;
  final String? reason;

  /// The part of the address that was asked for, never its query.
  final String? path;

  /// The English of a failure, for the log and where there is no screen. It
  /// leaves out a [subject] that is a name the user gave: nothing in a log would
  /// mark it as private.
  String get english => text ?? _english(this);

  @override
  bool operator ==(Object other) =>
      other is SourceFailure &&
      other.text == text &&
      other.problem == problem &&
      other.subject == subject &&
      other.status == status &&
      other.reason == reason &&
      other.path == path;

  @override
  int get hashCode => Object.hash(text, problem, subject, status, reason, path);

  @override
  String toString() => english;
}

String _english(SourceFailure failure) {
  final subject = failure.subject;
  final service = subject ?? "The server";
  return switch (failure.problem!) {
    SourceProblem.notAServer => "That is not a $subject server.",
    SourceProblem.noAnswer => "$service did not answer.",
    SourceProblem.noAccessToken => "$service sent no access token.",
    SourceProblem.refusedCredentials =>
      "$service refused the client id or secret.",
    SourceProblem.tokenRefused => "The server refused the token.",
    SourceProblem.signInRefused => "$service refused the sign-in.",
    SourceProblem.passwordRefused =>
      "The server refused the user name or password.",
    SourceProblem.reportedError =>
      subject == null ? "The server reported an error." : "Error $subject",
    SourceProblem.wrongPin => "Wrong PIN for that user.",
    SourceProblem.notFound => "Not found on $service.",
    SourceProblem.noPodcastLibrary => "The server has no library for podcasts.",
    SourceProblem.cannotSubscribe => "The source can't subscribe to podcasts.",
    SourceProblem.rateLimited =>
      "$service's rate limit was reached. Try again later.",
    SourceProblem.tooManyRedirects => "Too many redirects.",
    SourceProblem.unexpectedRedirect => "Unexpected redirect.",
    SourceProblem.cannotStream => "That track can't be streamed.",
    SourceProblem.notAProfile => "That is not a SoundCloud profile.",
    SourceProblem.notAFeed => "That is not a feed of episodes.",
    SourceProblem.unknownEpisode => "Unknown episode: $subject",
    SourceProblem.notInLibrary => "The item is not in the Plex library.",
    SourceProblem.noSignInCode => "plex.tv gave no sign-in code.",
    SourceProblem.noUserToken => "plex.tv gave no token for that user.",
    SourceProblem.signInTookTooLong => "The sign-in took too long.",
    SourceProblem.signInExpired => "The sign-in expired. Sign in again.",
    SourceProblem.cannotOpenBrowser => "Could not open the browser.",
    SourceProblem.portInUse =>
      "Port $subject is in use, so the browser can't send the sign-in back.",
    SourceProblem.serverAnswered =>
      "The server answered ${failure.status}"
          "${failure.reason == null || failure.reason!.isEmpty ? "" : " ${failure.reason}"}"
          "${failure.path == null || failure.path!.isEmpty ? "" : " to ${failure.path}"}.",
    SourceProblem.noSavedPassword => "No saved password for the source.",
    SourceProblem.passwordStoreUnavailable =>
      "The system's password storage can't be used.",
    SourceProblem.sourceRemoved => "The source was removed.",
    SourceProblem.unsupportedScheme => "Unsupported scheme '$subject'",
    SourceProblem.notAFile => "Not a file on a network share.",
    SourceProblem.fileNotFound => "Not found on the network share.",
    SourceProblem.cannotConnect =>
      "Could not connect to $subject: ${failure.reason}",
    SourceProblem.cannotReadSong => "The song can't be read from the library.",
  };
}
