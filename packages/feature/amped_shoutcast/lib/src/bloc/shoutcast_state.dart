part of "shoutcast_bloc.dart";

/// Which list the explorer shows.
@MappableEnum()
enum ShoutcastList { top, genre, search, favorites }

/// The directories the explorer can ask.
@MappableEnum()
enum ShoutcastSource {
  /// radio-browser.info: open, needs no key.
  radioBrowser,

  /// The Shoutcast directory: needs the user's developer key.
  shoutcast,
}

/// The directory, the key, the genres, the list on show and the favorites.
@MappableClass(
  generateMethods:
      GenerateMethods.copy | GenerateMethods.equals | GenerateMethods.stringify,
)
class ShoutcastState with ShoutcastStateMappable {
  const ShoutcastState({
    this.ready = false,
    this.source = ShoutcastSource.radioBrowser,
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

  /// The directory being asked.
  final ShoutcastSource source;

  /// The Shoutcast developer key; empty when there is none.
  final String key;

  final List<String> genres;

  final ShoutcastList list;

  /// The genre on show, when [list] is a genre.
  final String? genre;

  /// What was searched, when [list] is a search.
  final String query;

  /// The stations of the list on show, unless that is the favorites.
  final List<RadioStation> stations;

  final bool loading;

  /// Why the list could not be had: an `AuthError` for a key the directory
  /// refused, a `NetworkError` when it could not be reached.
  final AppError? error;

  final List<RadioStation> favorites;

  bool get hasKey => key.isNotEmpty;

  /// Whether the directory can be asked: Shoutcast needs the key.
  bool get usable => source == ShoutcastSource.radioBrowser || hasKey;

  /// The stations the list on show holds.
  List<RadioStation> get shown =>
      list == ShoutcastList.favorites ? favorites : stations;

  bool isFavorite(RadioStation station) => favorites.contains(station);
}
