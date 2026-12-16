part of "playlist_search_bloc.dart";

/// What the user does in Jump to file.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class PlaylistSearchEvent with PlaylistSearchEventMappable {
  const PlaylistSearchEvent();
}

/// The words were typed or edited.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class PlaylistSearchQueryChanged extends PlaylistSearchEvent
    with PlaylistSearchQueryChangedMappable {
  const PlaylistSearchQueryChanged(this.query);

  final String query;
}

/// The playlist gained, lost or changed entries.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class PlaylistSearchPlaylistChanged extends PlaylistSearchEvent
    with PlaylistSearchPlaylistChangedMappable {
  const PlaylistSearchPlaylistChanged();
}

/// The highlight moved [delta] matches down (negative: up), or to match
/// [to] when given.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class PlaylistSearchHighlightMoved extends PlaylistSearchEvent
    with PlaylistSearchHighlightMovedMappable {
  const PlaylistSearchHighlightMoved({this.delta = 0, this.to});

  final int delta;
  final int? to;
}
