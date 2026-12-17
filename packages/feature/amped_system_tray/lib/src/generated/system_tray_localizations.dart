import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'system_tray_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of SystemTrayLocalizations
/// returned by `SystemTrayLocalizations.of(context)`.
///
/// Applications need to include `SystemTrayLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/system_tray_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: SystemTrayLocalizations.localizationsDelegates,
///   supportedLocales: SystemTrayLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the SystemTrayLocalizations.supportedLocales
/// property.
abstract class SystemTrayLocalizations {
  SystemTrayLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static SystemTrayLocalizations of(BuildContext context) {
    return Localizations.of<SystemTrayLocalizations>(
      context,
      SystemTrayLocalizations,
    )!;
  }

  static const LocalizationsDelegate<SystemTrayLocalizations> delegate =
      _SystemTrayLocalizationsDelegate();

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

  /// Shown at the top of the system tray menu, in place of the track title, when no track is loaded.
  ///
  /// In en, this message translates to:
  /// **'Nothing playing'**
  String get nothingPlaying;

  /// Preferences checkbox: whether the system tray menu starts with the current track and the playback controls.
  ///
  /// In en, this message translates to:
  /// **'Show a mini-player at the top of the tray menu'**
  String get trayMiniPlayerShow;

  /// Preferences checkbox, under the tray mini-player option: whether the track's cover is shown in the tray menu.
  ///
  /// In en, this message translates to:
  /// **'Show album art'**
  String get trayMiniPlayerArtwork;

  /// Preferences checkbox, under the tray mini-player option: whether the elapsed time and progress bar are shown in the tray menu.
  ///
  /// In en, this message translates to:
  /// **'Show playback progress'**
  String get trayMiniPlayerProgress;

  /// Name of the Preferences page with the system tray options.
  ///
  /// In en, this message translates to:
  /// **'System Tray'**
  String get systemTrayPreferences;

  /// Explanation at the top of the System Tray preferences page.
  ///
  /// In en, this message translates to:
  /// **'Choose what happens when you close the main window. Amped can stay in the tray, playing, and come back from its menu.'**
  String get systemTrayHint;

  /// System Tray preference, macOS: show a tray icon and keep the Dock icon.
  ///
  /// In en, this message translates to:
  /// **'Use system tray (keep Dock icon)'**
  String get trayModeKeepDock;

  /// System Tray preference, Windows and Linux: show a tray icon and keep the taskbar entry while the windows are showing.
  ///
  /// In en, this message translates to:
  /// **'Use system tray (keep taskbar entry)'**
  String get trayModeKeepTaskbar;

  /// System Tray preference, Windows and Linux: show a tray icon and keep the windows off the taskbar.
  ///
  /// In en, this message translates to:
  /// **'Use system tray (hide taskbar entry)'**
  String get trayModeHideTaskbar;

  /// Explanation under the keep-Dock-icon tray mode on macOS.
  ///
  /// In en, this message translates to:
  /// **'Closing the main window hides Amped to the menu bar and keeps playing. The Dock icon stays.'**
  String get trayModeKeepDockHint;

  /// Explanation under the keep-taskbar-entry tray mode on Windows and Linux.
  ///
  /// In en, this message translates to:
  /// **'Closing the main window hides Amped to the tray and keeps playing. It has a taskbar entry while its windows are showing.'**
  String get trayModeKeepTaskbarHint;

  /// Explanation under the no-tray mode.
  ///
  /// In en, this message translates to:
  /// **'No tray icon. Closing the main window quits Amped.'**
  String get trayModeOffHint;

  /// Explanation under the hide-Dock-icon tray mode on macOS.
  ///
  /// In en, this message translates to:
  /// **'Amped lives in the menu bar only, with no Dock icon. Closing the main window hides it there.'**
  String get trayModeHideDockHint;

  /// Explanation under the hide-taskbar-entry tray mode on Windows and Linux.
  ///
  /// In en, this message translates to:
  /// **'Amped lives in the tray only, and its windows stay off the taskbar. Closing the main window hides it there.'**
  String get trayModeHideTaskbarHint;

  /// Heading above the options for what the tray menu shows.
  ///
  /// In en, this message translates to:
  /// **'Tray menu'**
  String get trayMenuSection;

  /// Heading above the tray mode options on the System Tray preferences page.
  ///
  /// In en, this message translates to:
  /// **'Behavior'**
  String get trayBehaviorSection;

  /// Shown on the System Tray preferences page when the desktop has no tray to put an icon in.
  ///
  /// In en, this message translates to:
  /// **'No system tray was found on this desktop, so Amped is not using one. Closing the main window quits.'**
  String get trayMissing;

  /// System Tray preference: no tray icon, and closing the main window quits.
  ///
  /// In en, this message translates to:
  /// **'Do not use system tray'**
  String get trayModeOff;

  /// System Tray preference, macOS: show a tray icon and remove the Dock icon.
  ///
  /// In en, this message translates to:
  /// **'Use system tray (hide Dock icon)'**
  String get trayModeHideDock;

  /// Line under the System Tray page title.
  ///
  /// In en, this message translates to:
  /// **'How Amped sits in the menu bar or tray, and what its mini player shows.'**
  String get systemTrayPreferencesHint;
}

class _SystemTrayLocalizationsDelegate
    extends LocalizationsDelegate<SystemTrayLocalizations> {
  const _SystemTrayLocalizationsDelegate();

  @override
  Future<SystemTrayLocalizations> load(Locale locale) {
    return SynchronousFuture<SystemTrayLocalizations>(
      lookupSystemTrayLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_SystemTrayLocalizationsDelegate old) => false;
}

SystemTrayLocalizations lookupSystemTrayLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return SystemTrayLocalizationsEn();
  }

  throw FlutterError(
    'SystemTrayLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
