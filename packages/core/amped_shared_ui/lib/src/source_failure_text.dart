import "package:amped_l10n/amped_l10n.dart";
import "package:amped_media_source/amped_media_source.dart";

/// What a failure of a source says, in the words of the user's language.
extension SourceFailureText on SourceFailure {
  /// The words of what a server said, or the app's wording of what it found.
  String describe(AppLocalizations l10n) {
    final text = this.text;
    if (text != null) return text;
    final service = subject;
    return switch (problem!) {
      SourceProblem.notAServer => l10n.sourceNotAServer(service ?? ""),
      SourceProblem.noAnswer =>
        service == null
            ? l10n.sourceNoAnswer
            : l10n.sourceNoAnswerFrom(service),
      SourceProblem.noAccessToken =>
        service == null
            ? l10n.sourceNoAccessToken
            : l10n.sourceNoAccessTokenFrom(service),
      SourceProblem.refusedCredentials =>
        service == null
            ? l10n.sourceRefusedCredentials
            : l10n.sourceRefusedCredentialsBy(service),
      SourceProblem.tokenRefused => l10n.sourceTokenRefused,
      SourceProblem.signInRefused =>
        service == null
            ? l10n.sourceSignInRefused
            : l10n.sourceSignInRefusedBy(service),
      SourceProblem.passwordRefused => l10n.sourcePasswordRefused,
      SourceProblem.reportedError =>
        service == null
            ? l10n.sourceReportedError
            : l10n.sourceReportedErrorCode(service),
      SourceProblem.wrongPin => l10n.sourceWrongPin,
      SourceProblem.notFound => l10n.sourceNotFound(service ?? ""),
      SourceProblem.noPodcastLibrary => l10n.sourceNoPodcastLibrary,
      SourceProblem.cannotSubscribe => l10n.sourceCannotSubscribe,
      SourceProblem.rateLimited => l10n.sourceRateLimited(service ?? ""),
      SourceProblem.tooManyRedirects => l10n.sourceTooManyRedirects,
      SourceProblem.unexpectedRedirect => l10n.sourceUnexpectedRedirect,
      SourceProblem.cannotStream => l10n.sourceCannotStream,
      SourceProblem.notAProfile => l10n.sourceNotAProfile,
      SourceProblem.notAFeed => l10n.sourceNotAFeed,
      SourceProblem.unknownEpisode => l10n.sourceUnknownEpisode(service ?? ""),
      SourceProblem.notInLibrary => l10n.sourceNotInLibrary,
      SourceProblem.noSignInCode => l10n.sourceNoSignInCode,
      SourceProblem.noUserToken => l10n.sourceNoUserToken,
      SourceProblem.signInTookTooLong => l10n.sourceSignInTookTooLong,
      SourceProblem.signInExpired => l10n.sourceSignInExpired,
      SourceProblem.cannotOpenBrowser => l10n.sourceCannotOpenBrowser,
      SourceProblem.portInUse => l10n.sourcePortInUse(service ?? ""),
      SourceProblem.noSavedPassword => l10n.sourceNoSavedPassword(
        service ?? "",
      ),
      SourceProblem.passwordStoreUnavailable =>
        l10n.sourcePasswordStoreUnavailable,
      SourceProblem.sourceRemoved => l10n.sourceRemoved(service ?? ""),
      SourceProblem.unsupportedScheme => l10n.sourceUnsupportedScheme(
        service ?? "",
      ),
      SourceProblem.notAFile => l10n.sourceNotAFile(service ?? ""),
      SourceProblem.fileNotFound => l10n.sourceFileNotFound(service ?? ""),
      SourceProblem.cannotConnect => l10n.sourceCannotConnect(
        service ?? "",
        reason ?? "",
      ),
      SourceProblem.cannotReadSong => l10n.sourceCannotReadSong,
      SourceProblem.serverAnswered => _answered(l10n),
    };
  }

  String _answered(AppLocalizations l10n) {
    final said = status == null
        ? ""
        : reason == null || reason!.isEmpty
        ? "$status"
        : "$status $reason";
    final asked = path == null || path!.isEmpty ? "none" : path!;
    final hint = switch (status) {
      400 => l10n.sourceHintBadRequest,
      404 => l10n.sourceHintNotFound,
      final code? when code >= 500 => l10n.sourceHintServerError,
      _ => null,
    };
    final answer = l10n.sourceServerAnswered(said, asked);
    return hint == null ? answer : "$answer $hint";
  }
}
