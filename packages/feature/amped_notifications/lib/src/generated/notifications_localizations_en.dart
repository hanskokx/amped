// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'notifications_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class NotificationsLocalizationsEn extends NotificationsLocalizations {
  NotificationsLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get notificationsShow => 'Show notifications';

  @override
  String get notificationsEnabledHint =>
      'Turn this off to disable all notifications, in-app and system.';

  @override
  String get skinNotifications => 'Skin Notifications';

  @override
  String get notificationShowAlways => 'Show always';

  @override
  String get notificationShowWindowshade => 'Show with windowshade / minimized';

  @override
  String get notificationShowMinimized => 'Show only when minimized';

  @override
  String get notificationDisableFullscreen => 'Disable in fullscreen';

  @override
  String get notificationShowArtwork => 'Show now playing artwork';

  @override
  String get notificationFadeIn => 'Fade in time';

  @override
  String get notificationHold => 'Hold time';

  @override
  String get notificationFadeOut => 'Fade out time';

  @override
  String notificationSeconds(String seconds) {
    return '$seconds s';
  }

  @override
  String get inAppNotifications => 'In-App Notifications';

  @override
  String get newEpisodeNotifications => 'New episodes';

  @override
  String get newEpisodeNotificationsHint =>
      'What happens when a new episode of a podcast has been found.';

  @override
  String get newEpisodeNotificationsToggle =>
      'Notify me when new podcast episodes are found';

  @override
  String get newEpisodeClickAction => 'When you click the notification';

  @override
  String get newEpisodeClickNothing => 'Do nothing';

  @override
  String get newEpisodeClickEnqueue => 'Add the new episodes to the playlist';

  @override
  String get newEpisodeClickPlay => 'Play the new episodes';

  @override
  String get notificationPosition => 'Notification position';

  @override
  String notificationPositionDisplayed(String position) {
    return 'Displayed $position';
  }

  @override
  String get notificationPositionTopLeft => 'top left';

  @override
  String get notificationPositionTopCenter => 'top center';

  @override
  String get notificationPositionTopRight => 'top right';

  @override
  String get notificationPositionBottomLeft => 'bottom left';

  @override
  String get notificationPositionBottomCenter => 'bottom center';

  @override
  String get notificationPositionBottomRight => 'bottom right';

  @override
  String get notificationsPreferencesHint =>
      'What Amped tells you about, and where those messages show.';

  @override
  String get notifications => 'Notifications';
}
