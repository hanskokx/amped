import "package:amped_core/amped_core.dart";
import "package:flutter_local_notifications/flutter_local_notifications.dart";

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

  /// The one initialization; null until asked for, or after it failed.
  Future<void>? _ready;

  /// The call before: they go one after the other, so that one withdrawn at
  /// once is not shown after all.
  Future<void> _last = Future.value();

  /// Not in line with the other calls: the user may leave the question
  /// unanswered for good.
  @override
  Future<Result<void, AppError>> requestPermission() => _guarded(
    "requestPermission",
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
    "show",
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
    "withdraw",
    () => _plugin.cancel(id: _id),
  );

  /// [call] in line after the calls before it.
  Future<Result<void, AppError>> _call(
    String method,
    Future<void> Function() call,
  ) {
    final result = _last.then((_) => _guarded(method, call));
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// [call] once the plugin is ready, with its failure logged for [method].
  Future<Result<void, AppError>> _guarded(
    String method,
    Future<void> Function() call,
  ) => Guard.run<void>(
    () async {
      await (_ready ??= _initialize());
      await call();
    },
    module: "SystemPhoneNotificationsApi",
    method: method,
  );

  /// Asks for no permission: that is [requestPermission]'s.
  Future<void> _initialize() async {
    try {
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
    } on Object {
      _ready = null;
      rethrow;
    }
  }
}
