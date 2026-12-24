import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'updates_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of UpdatesLocalizations
/// returned by `UpdatesLocalizations.of(context)`.
///
/// Applications need to include `UpdatesLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/updates_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: UpdatesLocalizations.localizationsDelegates,
///   supportedLocales: UpdatesLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the UpdatesLocalizations.supportedLocales
/// property.
abstract class UpdatesLocalizations {
  UpdatesLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static UpdatesLocalizations of(BuildContext context) {
    return Localizations.of<UpdatesLocalizations>(
      context,
      UpdatesLocalizations,
    )!;
  }

  static const LocalizationsDelegate<UpdatesLocalizations> delegate =
      _UpdatesLocalizationsDelegate();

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

  /// Heading of the update window.
  ///
  /// In en, this message translates to:
  /// **'Amped {version} is available.'**
  String updateAvailable(String version);

  /// Button of the update window that dismisses it.
  ///
  /// In en, this message translates to:
  /// **'Ignore'**
  String get updateIgnore;

  /// Button of the update window that opens the page to download the new release from.
  ///
  /// In en, this message translates to:
  /// **'Go to downloads'**
  String get updateDownload;

  /// The Preferences page about new releases of Amped.
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get updatePreferences;

  /// Heading above the update-check options on the Updates preferences page.
  ///
  /// In en, this message translates to:
  /// **'Update checks'**
  String get updateChecksSection;

  /// Choice for what to do about new releases.
  ///
  /// In en, this message translates to:
  /// **'Update automatically'**
  String get updateModeAutomatic;

  /// Explains the automatic update choice.
  ///
  /// In en, this message translates to:
  /// **'Download each new version to your Downloads folder and open it.'**
  String get updateModeAutomaticHint;

  /// Shown instead when Amped can't tell how it was installed.
  ///
  /// In en, this message translates to:
  /// **'Amped can\'t update this copy of itself.'**
  String get updateModeAutomaticUnavailable;

  /// Choice for what to do about new releases.
  ///
  /// In en, this message translates to:
  /// **'Only notify me'**
  String get updateModeNotify;

  /// Explains the notify choice.
  ///
  /// In en, this message translates to:
  /// **'Say when a new version is available.'**
  String get updateModeNotifyHint;

  /// Choice for what to do about new releases.
  ///
  /// In en, this message translates to:
  /// **'Don\'t check for updates'**
  String get updateModeOff;

  /// Explains the choice not to check.
  ///
  /// In en, this message translates to:
  /// **'Amped never looks for new versions.'**
  String get updateModeOffHint;

  /// Above the button that opens Amped's website.
  ///
  /// In en, this message translates to:
  /// **'You can also download and install any new version yourself.'**
  String get updateManualHint;

  /// Button that opens Amped's website to download it by hand.
  ///
  /// In en, this message translates to:
  /// **'Get it from the website'**
  String get updateWebsite;

  /// Button of the update window.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get updateInstall;

  /// Progress of the update's download.
  ///
  /// In en, this message translates to:
  /// **'Downloading... {percent}%'**
  String updateDownloading(int percent);

  /// Shown when the update couldn't be downloaded.
  ///
  /// In en, this message translates to:
  /// **'The download failed. Try again, or get it from the website.'**
  String get updateFailed;

  /// Button that retries the update's download.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get updateRetry;

  /// Button that opens the downloaded update.
  ///
  /// In en, this message translates to:
  /// **'Open installer'**
  String get updateOpenInstaller;

  /// Button that opens the folder the downloaded update is in.
  ///
  /// In en, this message translates to:
  /// **'Show in Downloads'**
  String get updateShowFile;

  /// Shown when the update is downloaded.
  ///
  /// In en, this message translates to:
  /// **'{file} is in your Downloads folder. Open it to install the update.'**
  String updateReady(String file);

  /// Shown on Android when the update is downloaded.
  ///
  /// In en, this message translates to:
  /// **'The update is downloaded. Open the installer to install it.'**
  String get updateReadyAndroid;

  /// Explains the automatic update choice on Android.
  ///
  /// In en, this message translates to:
  /// **'Download each new version and open the installer.'**
  String get updateModeAutomaticHintAndroid;

  /// Shown on macOS when the update is downloaded.
  ///
  /// In en, this message translates to:
  /// **'{file} is in your Downloads folder. Quit Amped, then drag the new version into Applications.'**
  String updateReadyMac(String file);

  /// Shown when an AppImage update is downloaded.
  ///
  /// In en, this message translates to:
  /// **'{file} is in your Downloads folder. Quit Amped, then run it in place of your old AppImage.'**
  String updateReadyAppImage(String file);

  /// Line under the Updates page title.
  ///
  /// In en, this message translates to:
  /// **'When Amped looks for a new version, and what it does when it finds one.'**
  String get updatePreferencesHint;
}

class _UpdatesLocalizationsDelegate
    extends LocalizationsDelegate<UpdatesLocalizations> {
  const _UpdatesLocalizationsDelegate();

  @override
  Future<UpdatesLocalizations> load(Locale locale) {
    return SynchronousFuture<UpdatesLocalizations>(
      lookupUpdatesLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_UpdatesLocalizationsDelegate old) => false;
}

UpdatesLocalizations lookupUpdatesLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return UpdatesLocalizationsEn();
  }

  throw FlutterError(
    'UpdatesLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
