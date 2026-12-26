import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'video_cast_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of VideoCastLocalizations
/// returned by `VideoCastLocalizations.of(context)`.
///
/// Applications need to include `VideoCastLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/video_cast_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: VideoCastLocalizations.localizationsDelegates,
///   supportedLocales: VideoCastLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the VideoCastLocalizations.supportedLocales
/// property.
abstract class VideoCastLocalizations {
  VideoCastLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static VideoCastLocalizations of(BuildContext context) {
    return Localizations.of<VideoCastLocalizations>(
      context,
      VideoCastLocalizations,
    )!;
  }

  static const LocalizationsDelegate<VideoCastLocalizations> delegate =
      _VideoCastLocalizationsDelegate();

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

  /// Video control that opens the list of cast devices to play the video on.
  ///
  /// In en, this message translates to:
  /// **'Cast to a device'**
  String get videoCast;

  /// Cast list entry shown while cast devices are looked for and none is found yet.
  ///
  /// In en, this message translates to:
  /// **'Looking for devices…'**
  String get videoCastSearching;

  /// Cast list entry shown when the search found no cast device.
  ///
  /// In en, this message translates to:
  /// **'No devices found'**
  String get videoCastNone;

  /// Cast list entry that looks for cast devices again.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get videoCastSearchAgain;

  /// Cast list entry that brings the video back to this computer.
  ///
  /// In en, this message translates to:
  /// **'Stop casting'**
  String get videoCastStop;

  /// Cast list heading while the video plays on a device. {device} is its name.
  ///
  /// In en, this message translates to:
  /// **'Casting to {device}'**
  String videoCastingTo(String device);

  /// Cast list message for a file in a format the devices can't play (Matroska, for one).
  ///
  /// In en, this message translates to:
  /// **'This kind of file can\'t be cast'**
  String get videoCastUnsupported;

  /// Cast list message when the video could not be played on the chosen device.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t cast to the device'**
  String get videoCastFailed;

  /// Title of the phone's Cast sheet while something is cast.
  ///
  /// In en, this message translates to:
  /// **'Casting'**
  String get videoCastSheetCasting;

  /// Under the device's name in the Cast sheet while it plays.
  ///
  /// In en, this message translates to:
  /// **'Playing now'**
  String get videoCastPlaying;

  /// Under the device's name in the Cast sheet while the cast is paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get videoCastPaused;

  /// Under a cast device's name while it is being connected to.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get videoCastConnecting;

  /// Note in the Cast sheet: closing the sheet does not end the cast.
  ///
  /// In en, this message translates to:
  /// **'Closing this keeps casting.'**
  String get videoCastKeepsGoing;

  /// Cast list row for playing on the phone or tablet itself.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get videoCastThisPhone;

  /// Cast list row for playing on the computer itself.
  ///
  /// In en, this message translates to:
  /// **'This computer'**
  String get videoCastThisComputer;

  /// Under a cast device's name: the protocol it speaks. A product name.
  ///
  /// In en, this message translates to:
  /// **'Chromecast'**
  String get videoCastChromecast;

  /// Under a cast device's name: the protocol it speaks. A product name.
  ///
  /// In en, this message translates to:
  /// **'FCast'**
  String get videoCastFcast;

  /// What a screen reader calls the volume slider of a cast device. {device} is its name.
  ///
  /// In en, this message translates to:
  /// **'{device} volume'**
  String videoCastVolume(String device);
}

class _VideoCastLocalizationsDelegate
    extends LocalizationsDelegate<VideoCastLocalizations> {
  const _VideoCastLocalizationsDelegate();

  @override
  Future<VideoCastLocalizations> load(Locale locale) {
    return SynchronousFuture<VideoCastLocalizations>(
      lookupVideoCastLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_VideoCastLocalizationsDelegate old) => false;
}

VideoCastLocalizations lookupVideoCastLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return VideoCastLocalizationsEn();
  }

  throw FlutterError(
    'VideoCastLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
