import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter/services.dart" show MethodChannel;

import "native_notifier.dart";

/// The system's notifications. A call that fails is returned as a `Result`.
abstract interface class NotificationsApi {
  /// Calls [callback] with the locations a notification carried when the
  /// user clicks it.
  void listenForClicks(void Function(List<String> locations) callback);

  /// Asks for permission to post notifications, where the system wants one.
  Future<Result<void, AppError>> requestPermission();

  /// Shows [title] over [body]; a new one replaces the one before.
  Future<Result<void, AppError>> show({
    required String title,
    required String body,
    Uint8List? artwork,
    List<String> locations = const [],
  });

  Future<void> dispose();
}

/// The operating system's notifications: Notification Center on macOS, a
/// toast on Windows, the desktop's notification daemon on Linux. A call that
/// fails is logged too.
class SystemNotificationsApi implements NotificationsApi {
  SystemNotificationsApi(MethodChannel channel)
    : _native = NativeNotifier(channel);

  final NativeNotifier _native;

  @override
  void listenForClicks(void Function(List<String> locations) callback) =>
      _native.onClicked = callback;

  @override
  Future<Result<void, AppError>> requestPermission() => _log(
    "Could not ask for notification permission",
    _native.requestPermission,
  );

  @override
  Future<Result<void, AppError>> show({
    required String title,
    required String body,
    Uint8List? artwork,
    List<String> locations = const [],
  }) => _log(
    "Could not show a system notification",
    () => _native.show(
      title: title,
      body: body,
      artwork: artwork,
      locations: locations,
    ),
  );

  @override
  Future<void> dispose() => _native.dispose();

  Future<Result<void, AppError>> _log(
    String message,
    Future<void> Function() call,
  ) async {
    final result = await guard(call);
    if (result.isFailure) {
      Arcane.log(
        message,
        metadata: {"error": result.error.message},
        level: Level.warning,
        module: "NotificationsApi",
      );
    }
    return result;
  }
}
