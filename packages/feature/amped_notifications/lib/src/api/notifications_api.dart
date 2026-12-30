import "dart:typed_data";

import "package:amped_core/amped_core.dart";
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
  Future<Result<void, AppError>> requestPermission() => _guarded(
    "requestPermission",
    _native.requestPermission,
  );

  @override
  Future<Result<void, AppError>> show({
    required String title,
    required String body,
    Uint8List? artwork,
    List<String> locations = const [],
  }) => _guarded(
    "show",
    () => _native.show(
      title: title,
      body: body,
      artwork: artwork,
      locations: locations,
    ),
  );

  @override
  Future<void> dispose() => _native.dispose();

  /// [call], with its failure logged for [method].
  Future<Result<void, AppError>> _guarded(
    String method,
    Future<void> Function() call,
  ) => Guard.run(call, module: "SystemNotificationsApi", method: method);
}
