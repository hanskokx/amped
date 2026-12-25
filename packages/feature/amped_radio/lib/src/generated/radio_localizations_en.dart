// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'radio_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class RadioLocalizationsEn extends RadioLocalizations {
  RadioLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get radioTitle => 'Radio Explorer';

  @override
  String get radioOffline =>
      'Can\'t reach the directory. Check your connection and try again.';

  @override
  String get radioFailed => 'The directory\'s answer could not be read.';

  @override
  String get radioRetry => 'Try again';

  @override
  String get radioSearchHint => 'Search a station, artist or genre';

  @override
  String get radioBrowse => 'Browse';

  @override
  String get radioTopStations => 'Top stations';

  @override
  String get radioFavorites => 'Favorites';

  @override
  String get radioGenres => 'Genres';

  @override
  String get radioNoStations => 'No stations found.';

  @override
  String get radioNoFavorites =>
      'No favorites yet. Press the heart on a station to keep it here.';

  @override
  String get radioNoFavoritesHold =>
      'No favorites yet. Touch and hold a station and choose \"Keep as a favorite\".';

  @override
  String get radioNoFavoritesRightClick =>
      'No favorites yet. Right-click a station and choose \"Keep as a favorite\".';

  @override
  String radioQuality(String codec, int bitrate) {
    return '$codec $bitrate kbps';
  }

  @override
  String get radioPlay => 'Play';

  @override
  String get radioAddToPlaylist => 'Add to playlist';

  @override
  String get radioAddFavorite => 'Keep as a favorite';

  @override
  String get radioRemoveFavorite => 'Remove from favorites';
}
