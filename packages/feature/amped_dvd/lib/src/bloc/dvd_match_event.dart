part of "dvd_match_bloc.dart";

/// What the user does in the window that picks a disc's film.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
sealed class DvdMatchEvent with DvdMatchEventMappable {
  const DvdMatchEvent();
}

/// The user searched for [query].
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class DvdMatchSearched extends DvdMatchEvent with DvdMatchSearchedMappable {
  const DvdMatchSearched(this.query);

  final String query;
}
