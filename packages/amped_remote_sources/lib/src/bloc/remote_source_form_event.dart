part of "remote_source_form_bloc.dart";

/// What the user does in the form for a remote source.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class RemoteSourceFormEvent with RemoteSourceFormEventMappable {
  const RemoteSourceFormEvent();
}

/// The user saved the form.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RemoteSourceFormSaved extends RemoteSourceFormEvent
    with RemoteSourceFormSavedMappable {
  const RemoteSourceFormSaved(this.request);

  final SourceSave request;
}

/// The user asked to sign in to Plex in the browser.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RemoteSourceFormPlexSignInRequested extends RemoteSourceFormEvent
    with RemoteSourceFormPlexSignInRequestedMappable {
  const RemoteSourceFormPlexSignInRequested();
}

/// The user asked for the Home users of the saved Plex source [id].
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RemoteSourceFormPlexUsersRequested extends RemoteSourceFormEvent
    with RemoteSourceFormPlexUsersRequestedMappable {
  const RemoteSourceFormPlexUsersRequested(this.id, {this.silent = false});

  final String id;

  /// Whether a lookup that fails says nothing: it was not asked for.
  final bool silent;
}

/// The user presented as [user] of the Plex Home, with the [pin] it asks for.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RemoteSourceFormPlexUserSwitched extends RemoteSourceFormEvent
    with RemoteSourceFormPlexUserSwitchedMappable {
  const RemoteSourceFormPlexUserSwitched(this.token, this.user, this.pin);

  final String token;
  final PlexUser user;
  final String? pin;
}

/// The user searched podcasts for [term].
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RemoteSourceFormPodcastsSearched extends RemoteSourceFormEvent
    with RemoteSourceFormPodcastsSearchedMappable {
  const RemoteSourceFormPodcastsSearched(this.term);

  final String term;
}

/// The user picked a podcast, or closed the results.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RemoteSourceFormPodcastResultsCleared extends RemoteSourceFormEvent
    with RemoteSourceFormPodcastResultsClearedMappable {
  const RemoteSourceFormPodcastResultsCleared();
}

/// The user removed the source [id].
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RemoteSourceFormRemoved extends RemoteSourceFormEvent
    with RemoteSourceFormRemovedMappable {
  const RemoteSourceFormRemoved(this.id);

  final String id;
}
