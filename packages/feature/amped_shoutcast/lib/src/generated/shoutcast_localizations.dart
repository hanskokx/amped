import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'shoutcast_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of ShoutcastLocalizations
/// returned by `ShoutcastLocalizations.of(context)`.
///
/// Applications need to include `ShoutcastLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/shoutcast_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: ShoutcastLocalizations.localizationsDelegates,
///   supportedLocales: ShoutcastLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the ShoutcastLocalizations.supportedLocales
/// property.
abstract class ShoutcastLocalizations {
  ShoutcastLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static ShoutcastLocalizations of(BuildContext context) {
    return Localizations.of<ShoutcastLocalizations>(
      context,
      ShoutcastLocalizations,
    )!;
  }

  static const LocalizationsDelegate<ShoutcastLocalizations> delegate =
      _ShoutcastLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Title of the window that browses internet radio station directories, and of its menu entry.
  ///
  /// In en, this message translates to:
  /// **'Radio Explorer'**
  String get shoutcastTitle;

  /// Name of the open radio station directory at radio-browser.info, a choice of the radio explorer.
  ///
  /// In en, this message translates to:
  /// **'Radio Browser'**
  String get shoutcastSourceRadioBrowser;

  /// Name of the Shoutcast station directory, a choice of the radio explorer.
  ///
  /// In en, this message translates to:
  /// **'Shoutcast'**
  String get shoutcastSourceShoutcast;

  /// Heading over the field where the user gives their Shoutcast developer key.
  ///
  /// In en, this message translates to:
  /// **'A Shoutcast developer key is needed'**
  String get shoutcastKeyHeading;

  /// Explains why the Shoutcast explorer asks for a key and where to get one.
  ///
  /// In en, this message translates to:
  /// **'The Shoutcast directory only answers to a developer key. Ask for yours at https://www.shoutcast.com/Developer and paste it here. Amped keeps it in your system\'s secure storage and sends it only to the directory.'**
  String get shoutcastKeyExplanation;

  /// Label of the field for the Shoutcast developer key.
  ///
  /// In en, this message translates to:
  /// **'Developer key'**
  String get shoutcastKeyLabel;

  /// Button that saves the Shoutcast developer key.
  ///
  /// In en, this message translates to:
  /// **'Use this key'**
  String get shoutcastKeySave;

  /// Button that removes the saved Shoutcast developer key.
  ///
  /// In en, this message translates to:
  /// **'Remove key'**
  String get shoutcastKeyForget;

  /// Shown when the Shoutcast directory refuses the developer key.
  ///
  /// In en, this message translates to:
  /// **'The directory did not accept this key. Check it and try again.'**
  String get shoutcastKeyRefused;

  /// Shown when a radio directory can't be reached.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the directory. Check your connection and try again.'**
  String get shoutcastOffline;

  /// Shown when a radio directory answers with something Amped can't read.
  ///
  /// In en, this message translates to:
  /// **'The directory\'s answer could not be read.'**
  String get shoutcastFailed;

  /// Button that asks the Shoutcast directory for the list again.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get shoutcastRetry;

  /// Hint of the search field of the Shoutcast explorer.
  ///
  /// In en, this message translates to:
  /// **'Search a station, artist or genre'**
  String get shoutcastSearchHint;

  /// List of the Shoutcast stations with the most listeners.
  ///
  /// In en, this message translates to:
  /// **'Top stations'**
  String get shoutcastTopStations;

  /// List of the stations the user kept in the Shoutcast explorer.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get shoutcastFavorites;

  /// Heading over the list of genres of the Shoutcast explorer.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get shoutcastGenres;

  /// Shown when a list of Shoutcast stations is empty.
  ///
  /// In en, this message translates to:
  /// **'No stations found.'**
  String get shoutcastNoStations;

  /// Shown when the user has kept no Shoutcast station.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet. Press the heart on a station to keep it here.'**
  String get shoutcastNoFavorites;

  /// How many people listen to a Shoutcast station.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 listener} other{{count} listeners}}'**
  String shoutcastListeners(int count);

  /// A station's format and bitrate, such as MP3 128 kbps.
  ///
  /// In en, this message translates to:
  /// **'{codec} {bitrate} kbps'**
  String shoutcastQuality(String codec, int bitrate);

  /// The track a Shoutcast station is playing now.
  ///
  /// In en, this message translates to:
  /// **'Now playing: {track}'**
  String shoutcastNowPlaying(String track);

  /// Tooltip of the button that plays a Shoutcast station.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get shoutcastPlay;

  /// Tooltip of the button that adds a Shoutcast station to the playlist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get shoutcastAddToPlaylist;

  /// Tooltip of the button that keeps a Shoutcast station.
  ///
  /// In en, this message translates to:
  /// **'Keep as a favorite'**
  String get shoutcastAddFavorite;

  /// Tooltip of the button that lets go of a favorite Shoutcast station.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get shoutcastRemoveFavorite;
}

class _ShoutcastLocalizationsDelegate
    extends LocalizationsDelegate<ShoutcastLocalizations> {
  const _ShoutcastLocalizationsDelegate();

  @override
  Future<ShoutcastLocalizations> load(Locale locale) {
    return SynchronousFuture<ShoutcastLocalizations>(
      lookupShoutcastLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_ShoutcastLocalizationsDelegate old) => false;
}

ShoutcastLocalizations lookupShoutcastLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return ShoutcastLocalizationsEn();
  }

  throw FlutterError(
    'ShoutcastLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
