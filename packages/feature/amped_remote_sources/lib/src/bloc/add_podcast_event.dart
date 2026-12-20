part of "add_podcast_bloc.dart";

/// What the user does in the dialog that adds podcasts.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class AddPodcastEvent with AddPodcastEventMappable {
  const AddPodcastEvent();
}

/// The user searched podcasts for [term].
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class AddPodcastSearched extends AddPodcastEvent
    with AddPodcastSearchedMappable {
  const AddPodcastSearched(this.term);

  final String term;
}

/// The user chose where the podcast at [feed] goes, which [request] says.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class AddPodcastSubscribed extends AddPodcastEvent
    with AddPodcastSubscribedMappable {
  const AddPodcastSubscribed(this.feed, this.request);

  final String feed;
  final SourceSave request;
}
