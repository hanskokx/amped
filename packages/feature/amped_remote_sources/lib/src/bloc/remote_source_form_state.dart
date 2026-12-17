part of "remote_source_form_bloc.dart";

/// What the form for a remote source shows besides what is typed.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RemoteSourceFormState with RemoteSourceFormStateMappable {
  const RemoteSourceFormState({
    this.saving = false,
    this.saved = false,
    this.signingIn = false,
    this.searching = false,
    this.error,
    this.results,
    this.plexSignIn,
    this.plexToken,
    this.plexSignIns = 0,
    this.switches = 0,
  });

  /// Whether the server is being contacted to save the source.
  final bool saving;

  /// Whether the source was saved (or removed): the form is done.
  final bool saved;
  final bool signingIn;
  final bool searching;

  /// What went wrong; a screen puts it into words for the user.
  final SourceFailure? error;

  /// What the last podcast search found; null when there is none to show.
  final List<PodcastSearchResult>? results;

  /// What the last Plex sign-in found.
  final PlexSignInResult? plexSignIn;

  /// The token of the Plex Home user presented as, after a switch.
  final String? plexToken;

  /// How many sign-ins and user switches are done, so that the form can tell
  /// a new one from one it has handled.
  final int plexSignIns;
  final int switches;
}
