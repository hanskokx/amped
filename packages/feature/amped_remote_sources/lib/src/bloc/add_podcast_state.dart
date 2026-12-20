part of "add_podcast_bloc.dart";

/// What the dialog that adds podcasts shows besides what is typed.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class AddPodcastState with AddPodcastStateMappable {
  const AddPodcastState({
    this.searching = false,
    this.subscribing,
    this.subscribed = const [],
    this.results,
    this.error,
  });

  final bool searching;

  /// The feed being subscribed to, or null when none is.
  final String? subscribing;

  /// The feeds subscribed to since the dialog opened.
  final List<String> subscribed;

  /// What the last search found; null before the first.
  final List<PodcastSearchResult>? results;

  /// What went wrong; the dialog puts it into words.
  final SourceFailure? error;
}
