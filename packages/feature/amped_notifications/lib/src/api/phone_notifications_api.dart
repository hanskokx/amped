import "package:amped_core/amped_core.dart";
import "package:flutter_local_notifications/flutter_local_notifications.dart";

import "logged_call.dart";

/// The one notification a phone posts itself, beside the system's media
/// controls: that Amped needs the user. A call that fails is returned as a
/// `Result`.
abstract interface class PhoneNotificationsApi {
  /// Asks for permission to post notifications, where the system wants one.
  /// Once the user has answered, the system does not ask again.
  Future<Result<void, AppError>> requestPermission();

  /// Shows [title], in place of what was shown before. The system shows
  /// nothing without the permission. A tap opens the app.
  Future<Result<void, AppError>> show(String title);

  /// Takes the notification away, if it is still there.
  Future<Result<void, AppError>> withdraw();
}

/// The notifications of Android, iPhone and iPad. A call that fails is logged
/// too. The desktops have `SystemNotificationsApi`.
class SystemPhoneNotificationsApi implements PhoneNotificationsApi {
  SystemPhoneNotificationsApi({
    required this.channelId,
    required this.channelName,
    required this.androidIcon,
  });

  /// Android's notification channel, and its name in the system's settings.
  final String channelId;
  final String channelName;

  /// The name of the drawable Android shows in the status bar.
  final String androidIcon;

  static const int _id = 1;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;

  /// The call before: they go one after the other, so that one withdrawn at
  /// once is not shown after all.
  Future<void> _last = Future.value();

  @override
  Future<Result<void, AppError>> requestPermission() => _call(
    "Could not ask for notification permission",
    () async {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, sound: true);
    },
  );

  @override
  Future<Result<void, AppError>> show(String title) => _call(
    "Could not show a notification",
    () => _plugin.show(
      id: _id,
      title: title,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    ),
  );

  @override
  Future<Result<void, AppError>> withdraw() => _call(
    "Could not take a notification away",
    () => _plugin.cancel(id: _id),
  );

  Future<Result<void, AppError>> _call(
    String message,
    Future<void> Function() call,
  ) {
    final result = _last.then(
      (_) => loggedCall<void>("PhoneNotificationsApi", message, () async {
        await _initialize();
        await call();
      }),
    );
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Asks for no permission: that is [requestPermission]'s.
  Future<void> _initialize() async {
    if (_ready) return;
    await _plugin.initialize(
      settings: InitializationSettings(
        android: AndroidInitializationSettings(androidIcon),
        iOS: const DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
    _ready = true;
  }
}
