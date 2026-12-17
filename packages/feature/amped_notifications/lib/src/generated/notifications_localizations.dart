import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'notifications_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of NotificationsLocalizations
/// returned by `NotificationsLocalizations.of(context)`.
///
/// Applications need to include `NotificationsLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/notifications_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: NotificationsLocalizations.localizationsDelegates,
///   supportedLocales: NotificationsLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the NotificationsLocalizations.supportedLocales
/// property.
abstract class NotificationsLocalizations {
  NotificationsLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static NotificationsLocalizations of(BuildContext context) {
    return Localizations.of<NotificationsLocalizations>(
      context,
      NotificationsLocalizations,
    )!;
  }

  static const LocalizationsDelegate<NotificationsLocalizations> delegate =
      _NotificationsLocalizationsDelegate();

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

  /// Preferences toggle: whether Amped shows playback notifications at all.
  ///
  /// In en, this message translates to:
  /// **'Show notifications'**
  String get notificationsShow;

  /// Hint under the master notifications switch.
  ///
  /// In en, this message translates to:
  /// **'Turn this off to disable all notifications, in-app and system.'**
  String get notificationsEnabledHint;

  /// Heading of the group of notification settings taken from the skin.
  ///
  /// In en, this message translates to:
  /// **'Skin Notifications'**
  String get skinNotifications;

  /// Notification option: show the notification whatever the window state.
  ///
  /// In en, this message translates to:
  /// **'Show always'**
  String get notificationShowAlways;

  /// Notification option: show the notification when the main window is shaded or minimized.
  ///
  /// In en, this message translates to:
  /// **'Show with windowshade / minimized'**
  String get notificationShowWindowshade;

  /// Notification option: show the notification only when the main window is minimized.
  ///
  /// In en, this message translates to:
  /// **'Show only when minimized'**
  String get notificationShowMinimized;

  /// Notification option: suppress notifications while a window is fullscreen.
  ///
  /// In en, this message translates to:
  /// **'Disable in fullscreen'**
  String get notificationDisableFullscreen;

  /// Notification option: include the now-playing artwork in the notification.
  ///
  /// In en, this message translates to:
  /// **'Show now playing artwork'**
  String get notificationShowArtwork;

  /// Label of the setting for how long the notification takes to fade in.
  ///
  /// In en, this message translates to:
  /// **'Fade in time'**
  String get notificationFadeIn;

  /// Label of the setting for how long the notification stays fully visible.
  ///
  /// In en, this message translates to:
  /// **'Hold time'**
  String get notificationHold;

  /// Label of the setting for how long the notification takes to fade out.
  ///
  /// In en, this message translates to:
  /// **'Fade out time'**
  String get notificationFadeOut;

  /// Value label of a duration setting. {seconds} is the number of seconds, as text.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String notificationSeconds(String seconds);

  /// Heading of the group of notification settings for notifications drawn by Amped.
  ///
  /// In en, this message translates to:
  /// **'In-App Notifications'**
  String get inAppNotifications;

  /// Heading of the notification settings for newly added podcast episodes.
  ///
  /// In en, this message translates to:
  /// **'New episodes'**
  String get newEpisodeNotifications;

  /// Explains the notification settings for newly found podcast episodes.
  ///
  /// In en, this message translates to:
  /// **'What happens when a new episode of a podcast has been found.'**
  String get newEpisodeNotificationsHint;

  /// Label of the setting for whether to notify the user when podcast episodes are found.
  ///
  /// In en, this message translates to:
  /// **'Notify me when new podcast episodes are found'**
  String get newEpisodeNotificationsToggle;

  /// Label of the setting for what clicking the notification of new podcast episodes does.
  ///
  /// In en, this message translates to:
  /// **'When you click the notification'**
  String get newEpisodeClickAction;

  /// Choice for clicking the new-episode notification: it only goes away.
  ///
  /// In en, this message translates to:
  /// **'Do nothing'**
  String get newEpisodeClickNothing;

  /// Choice for clicking the new-episode notification: the episodes are added to the end of the playlist.
  ///
  /// In en, this message translates to:
  /// **'Add the new episodes to the playlist'**
  String get newEpisodeClickEnqueue;

  /// Choice for clicking the new-episode notification: the episodes are added to the playlist and the first one plays.
  ///
  /// In en, this message translates to:
  /// **'Play the new episodes'**
  String get newEpisodeClickPlay;

  /// Label of the setting for where on the screen notifications appear.
  ///
  /// In en, this message translates to:
  /// **'Notification position'**
  String get notificationPosition;

  /// Summary of the chosen notification position. {position} is one of the notification position names.
  ///
  /// In en, this message translates to:
  /// **'Displayed {position}'**
  String notificationPositionDisplayed(String position);

  /// Notification position name: top left of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'top left'**
  String get notificationPositionTopLeft;

  /// Notification position name: top center of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'top center'**
  String get notificationPositionTopCenter;

  /// Notification position name: top right of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'top right'**
  String get notificationPositionTopRight;

  /// Notification position name: bottom left of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'bottom left'**
  String get notificationPositionBottomLeft;

  /// Notification position name: bottom center of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'bottom center'**
  String get notificationPositionBottomCenter;

  /// Notification position name: bottom right of the screen. Lowercase because it is inserted into a sentence.
  ///
  /// In en, this message translates to:
  /// **'bottom right'**
  String get notificationPositionBottomRight;

  /// Line under the Notifications page title.
  ///
  /// In en, this message translates to:
  /// **'What Amped tells you about, and where those messages show.'**
  String get notificationsPreferencesHint;

  /// Preferences page and heading for notification settings.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;
}

class _NotificationsLocalizationsDelegate
    extends LocalizationsDelegate<NotificationsLocalizations> {
  const _NotificationsLocalizationsDelegate();

  @override
  Future<NotificationsLocalizations> load(Locale locale) {
    return SynchronousFuture<NotificationsLocalizations>(
      lookupNotificationsLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_NotificationsLocalizationsDelegate old) => false;
}

NotificationsLocalizations lookupNotificationsLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return NotificationsLocalizationsEn();
  }

  throw FlutterError(
    'NotificationsLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
