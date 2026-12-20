part of "shoutcast_bloc.dart";

/// Which list the explorer shows.
@MappableEnum()
enum ShoutcastList { top, genre, search, favorites }

/// The key, the genres, the list on show and the favorites.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastState with ShoutcastStateMappable {
  const ShoutcastState({
    this.ready = false,
    this.key = "",
    this.genres = const [],
    this.list = ShoutcastList.top,
    this.genre,
    this.query = "",
    this.stations = const [],
    this.loading = false,
    this.error,
    this.favorites = const [],
  });

  /// Whether the saved key and favorites have been read.
  final bool ready;

  /// The developer key; empty when there is none.
  final String key;

  final List<String> genres;

  final ShoutcastList list;

  /// The genre on show, when [list] is a genre.
  final String? genre;

  /// What was searched, when [list] is a search.
  final String query;

  /// The stations of the list on show, unless that is the favorites.
  final List<ShoutcastStation> stations;

  final bool loading;

  /// Why the list could not be had: an `AuthError` for a key the directory
  /// refused, a `NetworkError` when it could not be reached.
  final AppError? error;

  final List<ShoutcastStation> favorites;

  bool get hasKey => key.isNotEmpty;

  /// The stations the list on show holds.
  List<ShoutcastStation> get shown =>
      list == ShoutcastList.favorites ? favorites : stations;

  bool isFavorite(ShoutcastStation station) => favorites.contains(station);
}
