part of "shoutcast_bloc.dart";

/// What happens in the explorer: it opens, the user gives a key, picks a
/// list, searches or keeps a station.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class ShoutcastEvent with ShoutcastEventMappable {
  const ShoutcastEvent();
}

/// The explorer opened: read the key and the favorites, and list the top
/// stations when there is a key.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastStarted extends ShoutcastEvent with ShoutcastStartedMappable {
  const ShoutcastStarted();
}

/// The user chose which directory to browse.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastSourceChosen extends ShoutcastEvent
    with ShoutcastSourceChosenMappable {
  const ShoutcastSourceChosen(this.source);

  final ShoutcastSource source;
}

/// The user gave a developer key.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastKeySaved extends ShoutcastEvent with ShoutcastKeySavedMappable {
  const ShoutcastKeySaved(this.key);

  final String key;
}

/// The user took the key back out.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastKeyForgotten extends ShoutcastEvent
    with ShoutcastKeyForgottenMappable {
  const ShoutcastKeyForgotten();
}

/// The user chose the top stations.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastTopChosen extends ShoutcastEvent
    with ShoutcastTopChosenMappable {
  const ShoutcastTopChosen();
}

/// The user chose a genre.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastGenreChosen extends ShoutcastEvent
    with ShoutcastGenreChosenMappable {
  const ShoutcastGenreChosen(this.genre);

  final String genre;
}

/// The user searched; a blank search shows the top stations.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastSearched extends ShoutcastEvent with ShoutcastSearchedMappable {
  const ShoutcastSearched(this.query);

  final String query;
}

/// The user chose the favorites.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastFavoritesChosen extends ShoutcastEvent
    with ShoutcastFavoritesChosenMappable {
  const ShoutcastFavoritesChosen();
}

/// The user asked for the list again.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastRefreshed extends ShoutcastEvent
    with ShoutcastRefreshedMappable {
  const ShoutcastRefreshed();
}

/// The user kept a station, or let it go.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastFavoriteToggled extends ShoutcastEvent
    with ShoutcastFavoriteToggledMappable {
  const ShoutcastFavoriteToggled(this.station);

  final RadioStation station;
}
