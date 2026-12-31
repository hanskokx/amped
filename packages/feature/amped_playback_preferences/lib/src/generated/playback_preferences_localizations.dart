import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'playback_preferences_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of PlaybackPreferencesLocalizations
/// returned by `PlaybackPreferencesLocalizations.of(context)`.
///
/// Applications need to include `PlaybackPreferencesLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/playback_preferences_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: PlaybackPreferencesLocalizations.localizationsDelegates,
///   supportedLocales: PlaybackPreferencesLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the PlaybackPreferencesLocalizations.supportedLocales
/// property.
abstract class PlaybackPreferencesLocalizations {
  PlaybackPreferencesLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static PlaybackPreferencesLocalizations of(BuildContext context) {
    return Localizations.of<PlaybackPreferencesLocalizations>(
      context,
      PlaybackPreferencesLocalizations,
    )!;
  }

  static const LocalizationsDelegate<PlaybackPreferencesLocalizations>
  delegate = _PlaybackPreferencesLocalizationsDelegate();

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

  /// Hint under the switch that resumes podcasts and audiobooks automatically.
  ///
  /// In en, this message translates to:
  /// **'When off, Amped asks before continuing where you left off.'**
  String get autoResumeHint;

  /// Heading of the group of resume settings on the Audio preferences page, and of the Media Library's section for podcasts and audiobooks.
  ///
  /// In en, this message translates to:
  /// **'Audiobooks and Podcasts'**
  String get audiobooksAndPodcasts;

  /// Heading of the group of playback options on the Audio preferences page.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get playbackPreferences;

  /// Video preference: open the video window automatically when a video starts playing.
  ///
  /// In en, this message translates to:
  /// **'Show the video window when a video starts'**
  String get videoAutoOpen;

  /// Video preference: close the video window automatically when the video stops.
  ///
  /// In en, this message translates to:
  /// **'Hide the video window when the video stops'**
  String get videoAutoClose;

  /// Video preference: stop playback when the video window is closed.
  ///
  /// In en, this message translates to:
  /// **'Stop playback when the video window is closed'**
  String get videoStopOnClose;

  /// Hint under the stop-on-close video preference explaining the Shift shortcut.
  ///
  /// In en, this message translates to:
  /// **'Hold Shift while closing the window to keep playing.'**
  String get videoStopOnCloseHint;

  /// Subtitle of the crossfade switch in Preferences: what crossfading does.
  ///
  /// In en, this message translates to:
  /// **'The end of one track fades out as the next fades in, with no gap between them.'**
  String get crossfadeHint;

  /// Subtitle of the time remaining switch in Preferences: what the time display shows when it is on.
  ///
  /// In en, this message translates to:
  /// **'Shows how much of the track is left, counting down, instead of how much has played.'**
  String get timeRemainingHint;

  /// Subtitle of the keep-pitch switch in Preferences: what turning it off does.
  ///
  /// In en, this message translates to:
  /// **'When off, faster speeds raise the pitch and slower speeds lower it.'**
  String get keepPitchHint;

  /// Subtitle of the actual-time switch in Preferences: what the time displays count when it is on.
  ///
  /// In en, this message translates to:
  /// **'Counts the real seconds a track takes at the current speed, instead of the track\'s own seconds.'**
  String get actualTimeHint;

  /// Line under the Video page title.
  ///
  /// In en, this message translates to:
  /// **'How video starts, resumes and plays back.'**
  String get videoPreferencesHint;

  /// Name of the Preferences page with the audio options: resuming podcasts and audiobooks, crossfade and the time display.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get audio;
}

class _PlaybackPreferencesLocalizationsDelegate
    extends LocalizationsDelegate<PlaybackPreferencesLocalizations> {
  const _PlaybackPreferencesLocalizationsDelegate();

  @override
  Future<PlaybackPreferencesLocalizations> load(Locale locale) {
    return SynchronousFuture<PlaybackPreferencesLocalizations>(
      lookupPlaybackPreferencesLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_PlaybackPreferencesLocalizationsDelegate old) => false;
}

PlaybackPreferencesLocalizations lookupPlaybackPreferencesLocalizations(
  Locale locale,
) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return PlaybackPreferencesLocalizationsEn();
  }

  throw FlutterError(
    'PlaybackPreferencesLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
