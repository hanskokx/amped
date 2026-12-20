// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'shoutcast_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class ShoutcastLocalizationsEn extends ShoutcastLocalizations {
  ShoutcastLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get shoutcastTitle => 'Radio Explorer';

  @override
  String get shoutcastSourceRadioBrowser => 'Radio Browser';

  @override
  String get shoutcastSourceShoutcast => 'Shoutcast';

  @override
  String get shoutcastKeyHeading => 'A Shoutcast developer key is needed';

  @override
  String get shoutcastKeyExplanation =>
      'The Shoutcast directory only answers to a developer key. Ask for yours at https://www.shoutcast.com/Developer and paste it here. Amped keeps it in your system\'s secure storage and sends it only to the directory.';

  @override
  String get shoutcastKeyLabel => 'Developer key';

  @override
  String get shoutcastKeySave => 'Use this key';

  @override
  String get shoutcastKeyForget => 'Remove key';

  @override
  String get shoutcastKeyRefused =>
      'The directory did not accept this key. Check it and try again.';

  @override
  String get shoutcastOffline =>
      'Can\'t reach the directory. Check your connection and try again.';

  @override
  String get shoutcastFailed => 'The directory\'s answer could not be read.';

  @override
  String get shoutcastRetry => 'Try again';

  @override
  String get shoutcastSearchHint => 'Search a station, artist or genre';

  @override
  String get shoutcastTopStations => 'Top stations';

  @override
  String get shoutcastFavorites => 'Favorites';

  @override
  String get shoutcastGenres => 'Genres';

  @override
  String get shoutcastNoStations => 'No stations found.';

  @override
  String get shoutcastNoFavorites =>
      'No favorites yet. Press the heart on a station to keep it here.';

  @override
  String shoutcastListeners(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count listeners',
      one: '1 listener',
    );
    return '$_temp0';
  }

  @override
  String shoutcastQuality(String codec, int bitrate) {
    return '$codec $bitrate kbps';
  }

  @override
  String shoutcastNowPlaying(String track) {
    return 'Now playing: $track';
  }

  @override
  String get shoutcastPlay => 'Play';

  @override
  String get shoutcastAddToPlaylist => 'Add to playlist';

  @override
  String get shoutcastAddFavorite => 'Keep as a favorite';

  @override
  String get shoutcastRemoveFavorite => 'Remove from favorites';
}
