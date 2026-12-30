import "dart:async";
import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:webos_bus/webos_bus.dart";

import "../app/media_session.dart";

/// webOS's banners. Only a JavaScript app may post one, so
/// `flutter_webos_ce` puts a hidden one beside Amped, which is launched with
/// what to say.
class WebOSNotifications implements PhoneNotificationsApi {
  WebOSNotifications(this._bus, {String? appId})
    : _appId = appId ?? Platform.environment["FLUTTER_WEBOS_APP_ID"];

  final WebOSBus _bus;
  final String? _appId;

  /// webOS asks no one.
  @override
  Future<Result<void, AppError>> requestPermission() async =>
      const Result.ok(null);

  @override
  Future<Result<void, AppError>> show(String title, {String? body}) =>
      _post("Could not show a banner", {"title": title, "body": ?body});

  @override
  Future<Result<void, AppError>> withdraw() =>
      _post("Could not take a banner away", {"clear": true});

  Future<Result<void, AppError>> _post(
    String failure,
    Map<String, Object?> params,
  ) async {
    final result = await guard<void>(() async {
      final answer = await _bus.call(
        "palm://com.palm.applicationManager/launch",
        {"id": "$_appId.notify", "params": params},
      );
      if (answer["returnValue"] == false) {
        throw PlatformException(
          code: "webos",
          message: "${answer["errorText"]}",
        );
      }
    });
    if (result.isFailure) {
      Arcane.log(
        failure,
        metadata: {"error": "${result.error}"},
        level: Level.warning,
        module: "WebOSNotifications",
      );
    }
    return result;
  }
}

/// What a phone's media notification tells, as a banner: each track that
/// starts to play while Amped is not in front.
class WebOSMediaSession implements MediaSession {
  WebOSMediaSession(this._notifications);

  final WebOSNotifications _notifications;
  Object? _announced;

  @override
  Future<void> setNowPlaying(Map<String, Object?> info) async {
    final title = info["title"] as String?;
    if (info["state"] != "playing" || title == null) return;
    if (info["track"] == _announced) return;
    _announced = info["track"];
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle == null || lifecycle == AppLifecycleState.resumed) return;
    await _notifications.show(title, body: info["artist"] as String?);
  }

  @override
  Future<void> setArtwork(Uint8List? bytes) async {}

  @override
  Future<void> dispose() async {}
}
