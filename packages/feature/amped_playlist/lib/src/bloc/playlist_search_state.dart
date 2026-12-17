part of "playlist_search_bloc.dart";

/// What Jump to file shows.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class PlaylistSearchState with PlaylistSearchStateMappable {
  const PlaylistSearchState({
    this.query = "",
    this.matches = const [],
    this.highlight = 0,
  });

  final String query;

  /// The entries that match [query], best first.
  final List<PlaylistMatch> matches;

  /// The row of [matches] that is highlighted.
  final int highlight;

  /// Whether there are words to search for.
  bool get searching => query.trim().isNotEmpty;

  /// The highlighted match, if there is one.
  PlaylistMatch? get highlighted =>
      matches.isEmpty ? null : matches[highlight.clamp(0, matches.length - 1)];
}
