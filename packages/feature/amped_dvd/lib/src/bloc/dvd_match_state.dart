part of "dvd_match_bloc.dart";

/// Where the search is.
enum DvdMatchPhase { idle, searching, done, failed }

@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class DvdMatchState with DvdMatchStateMappable {
  const DvdMatchState({
    this.phase = DvdMatchPhase.idle,
    this.results = const [],
  });

  final DvdMatchPhase phase;

  /// The films found, or the ones the disc's own search found before.
  final List<MovieMatch> results;
}
