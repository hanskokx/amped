import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'dvd_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of DvdLocalizations
/// returned by `DvdLocalizations.of(context)`.
///
/// Applications need to include `DvdLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/dvd_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: DvdLocalizations.localizationsDelegates,
///   supportedLocales: DvdLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the DvdLocalizations.supportedLocales
/// property.
abstract class DvdLocalizations {
  DvdLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static DvdLocalizations of(BuildContext context) {
    return Localizations.of<DvdLocalizations>(context, DvdLocalizations)!;
  }

  static const LocalizationsDelegate<DvdLocalizations> delegate =
      _DvdLocalizationsDelegate();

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

  /// The name of a title of a DVD that is not its main film.
  ///
  /// In en, this message translates to:
  /// **'Title {number}'**
  String dvdTitleNumber(int number);

  /// Shown in the library for a DVD with nothing to play.
  ///
  /// In en, this message translates to:
  /// **'This disc has no video titles.'**
  String get dvdEmpty;

  /// Shown beside a DVD in the library tree that Amped cannot play because its video is scrambled.
  ///
  /// In en, this message translates to:
  /// **'Copy-protected'**
  String get dvdProtectedMark;

  /// The heading of the notice when the user tries to play a copy-protected DVD.
  ///
  /// In en, this message translates to:
  /// **'Can’t play “{title}”'**
  String dvdProtectedTitle(String title);

  /// Why a copy-protected DVD does not play.
  ///
  /// In en, this message translates to:
  /// **'This disc is copy-protected, and Amped does not decrypt discs. Discs without copy protection play.'**
  String get dvdProtectedBody;

  /// Shown when a DVD title is asked for after the disc was taken out.
  ///
  /// In en, this message translates to:
  /// **'The disc is no longer in the drive.'**
  String get dvdGoneBody;

  /// A context menu item of a DVD in the library that opens the window to pick which film the disc is.
  ///
  /// In en, this message translates to:
  /// **'Choose the Film…'**
  String get dvdMenuChoose;

  /// A context menu item of a DVD in the library that searches for its film again.
  ///
  /// In en, this message translates to:
  /// **'Look the Film Up Again'**
  String get dvdMenuLookUp;

  /// The title of the window where the user picks the film a DVD is.
  ///
  /// In en, this message translates to:
  /// **'Choose the Film'**
  String get dvdChooseTitle;

  /// The hint of the search field in the window that picks a DVD's film.
  ///
  /// In en, this message translates to:
  /// **'Search for a film'**
  String get dvdChooseHint;

  /// The button that searches for the film.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get dvdChooseSearch;

  /// Shown when the search found no film.
  ///
  /// In en, this message translates to:
  /// **'No film found. Try another title, or use what you typed.'**
  String get dvdChooseNone;

  /// Shown when the search could not reach the service.
  ///
  /// In en, this message translates to:
  /// **'The search did not work. Check the connection, or use what you typed.'**
  String get dvdChooseFailed;

  /// The button that names the disc with what the user typed, without choosing a film.
  ///
  /// In en, this message translates to:
  /// **'Use This Name'**
  String get dvdChooseUseTyped;

  /// The button that closes the window without choosing.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get dvdChooseCancel;

  /// Shown above the candidates when several films fit the disc and none was chosen.
  ///
  /// In en, this message translates to:
  /// **'Amped is not sure which film this is. Pick the right one.'**
  String get dvdChooseUnsure;

  /// Credits the source of the film details.
  ///
  /// In en, this message translates to:
  /// **'Film details from Wikipedia.'**
  String get dvdChooseSource;

  /// A film's title with the year it came out.
  ///
  /// In en, this message translates to:
  /// **'{title} ({year})'**
  String dvdFilmYear(String title, int year);
}

class _DvdLocalizationsDelegate
    extends LocalizationsDelegate<DvdLocalizations> {
  const _DvdLocalizationsDelegate();

  @override
  Future<DvdLocalizations> load(Locale locale) {
    return SynchronousFuture<DvdLocalizations>(lookupDvdLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_DvdLocalizationsDelegate old) => false;
}

DvdLocalizations lookupDvdLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return DvdLocalizationsEn();
  }

  throw FlutterError(
    'DvdLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
