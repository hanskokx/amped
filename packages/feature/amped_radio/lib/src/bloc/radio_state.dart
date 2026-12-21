part of "radio_bloc.dart";

/// Which list the explorer shows.
@MappableEnum()
enum RadioList { top, genre, search, favorites }

/// The genres, the list on show and the favorites.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class RadioState with RadioStateMappable {
  const RadioState({
    this.ready = false,
    this.genres = const [],
    this.list = RadioList.top,
    this.genre,
    this.query = "",
    this.stations = const [],
    this.loading = false,
    this.error,
    this.favorites = const [],
  });

  /// Whether the saved favorites have been read.
  final bool ready;

  final List<String> genres;

  final RadioList list;

  /// The genre on show, when [list] is a genre.
  final String? genre;

  /// What was searched, when [list] is a search.
  final String query;

  /// The stations of the list on show, unless that is the favorites.
  final List<RadioStation> stations;

  final bool loading;

  /// Why the list could not be had: a `NetworkError` when the directory could
  /// not be reached.
  final AppError? error;

  final List<RadioStation> favorites;

  /// The stations the list on show holds.
  List<RadioStation> get shown =>
      list == RadioList.favorites ? favorites : stations;

  bool isFavorite(RadioStation station) => favorites.contains(station);
}
