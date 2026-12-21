part of "radio_bloc.dart";

/// What happens in the explorer: it opens, the user picks a
/// list, searches or keeps a station.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class RadioEvent with RadioEventMappable {
  const RadioEvent();
}

/// The explorer opened: read the favorites and list the top stations.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RadioStarted extends RadioEvent with RadioStartedMappable {
  const RadioStarted();
}

/// The user chose the top stations.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RadioTopChosen extends RadioEvent with RadioTopChosenMappable {
  const RadioTopChosen();
}

/// The user chose a genre.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RadioGenreChosen extends RadioEvent with RadioGenreChosenMappable {
  const RadioGenreChosen(this.genre);

  final String genre;
}

/// The user searched; a blank search shows the top stations.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RadioSearched extends RadioEvent with RadioSearchedMappable {
  const RadioSearched(this.query);

  final String query;
}

/// The user chose the favorites.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RadioFavoritesChosen extends RadioEvent
    with RadioFavoritesChosenMappable {
  const RadioFavoritesChosen();
}

/// The user asked for the list again.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RadioRefreshed extends RadioEvent with RadioRefreshedMappable {
  const RadioRefreshed();
}

/// The user kept a station, or let it go.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RadioFavoriteToggled extends RadioEvent
    with RadioFavoriteToggledMappable {
  const RadioFavoriteToggled(this.station);

  final RadioStation station;
}

/// Stations to keep as favorites, such as the streams of the selected
/// playlist entries; the ones already kept stay as they are.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RadioStationsKept extends RadioEvent with RadioStationsKeptMappable {
  const RadioStationsKept(this.stations);

  final List<RadioStation> stations;
}

/// Stations to let go of.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RadioStationsDropped extends RadioEvent
    with RadioStationsDroppedMappable {
  const RadioStationsDropped(this.stations);

  final List<RadioStation> stations;
}
