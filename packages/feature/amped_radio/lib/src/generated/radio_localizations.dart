import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'radio_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of RadioLocalizations
/// returned by `RadioLocalizations.of(context)`.
///
/// Applications need to include `RadioLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/radio_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: RadioLocalizations.localizationsDelegates,
///   supportedLocales: RadioLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the RadioLocalizations.supportedLocales
/// property.
abstract class RadioLocalizations {
  RadioLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static RadioLocalizations of(BuildContext context) {
    return Localizations.of<RadioLocalizations>(context, RadioLocalizations)!;
  }

  static const LocalizationsDelegate<RadioLocalizations> delegate =
      _RadioLocalizationsDelegate();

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
  String get radioTitle;

  /// Shown when a radio directory can't be reached.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the directory. Check your connection and try again.'**
  String get radioOffline;

  /// Shown when a radio directory answers with something Amped can't read.
  ///
  /// In en, this message translates to:
  /// **'The directory\'s answer could not be read.'**
  String get radioFailed;

  /// Button that asks the radio directory for the list again.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get radioRetry;

  /// Hint of the search field of the radio explorer.
  ///
  /// In en, this message translates to:
  /// **'Search a station, artist or genre'**
  String get radioSearchHint;

  /// The Media Library's radio source that browses and searches the station directory.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get radioBrowse;

  /// List of the radio stations with the most listeners.
  ///
  /// In en, this message translates to:
  /// **'Top stations'**
  String get radioTopStations;

  /// List of the stations the user kept in the radio explorer.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get radioFavorites;

  /// Heading over the list of genres of the radio explorer.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get radioGenres;

  /// Shown when a list of radio stations is empty.
  ///
  /// In en, this message translates to:
  /// **'No stations found.'**
  String get radioNoStations;

  /// Shown when the user has kept no radio station.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet. Press the heart on a station to keep it here.'**
  String get radioNoFavorites;

  /// Shown by touch in the Media Library when the user has kept no radio station. The quoted words are the menu entry radioAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet. Touch and hold a station and choose \"Keep as a favorite\".'**
  String get radioNoFavoritesHold;

  /// Shown in the desktop Media Library when the user has kept no radio station. The quoted words are the menu entry radioAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet. Right-click a station and choose \"Keep as a favorite\".'**
  String get radioNoFavoritesRightClick;

  /// A station's format and bitrate, such as MP3 128 kbps.
  ///
  /// In en, this message translates to:
  /// **'{codec} {bitrate} kbps'**
  String radioQuality(String codec, int bitrate);

  /// Tooltip of the button that plays a radio station.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get radioPlay;

  /// Tooltip of the button that adds a radio station to the playlist.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get radioAddToPlaylist;

  /// Tooltip of the button that keeps a radio station.
  ///
  /// In en, this message translates to:
  /// **'Keep as a favorite'**
  String get radioAddFavorite;

  /// Tooltip of the button that lets go of a favorite radio station.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get radioRemoveFavorite;
}

class _RadioLocalizationsDelegate
    extends LocalizationsDelegate<RadioLocalizations> {
  const _RadioLocalizationsDelegate();

  @override
  Future<RadioLocalizations> load(Locale locale) {
    return SynchronousFuture<RadioLocalizations>(
      lookupRadioLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_RadioLocalizationsDelegate old) => false;
}

RadioLocalizations lookupRadioLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return RadioLocalizationsEn();
  }

  throw FlutterError(
    'RadioLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
