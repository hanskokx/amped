import "dart:async";

import "package:flutter/services.dart";
import "package:volume_controller/volume_controller.dart";
import "package:webos_bus/webos_bus.dart";

/// webOS's media volume, in the shape the phones' volume has: what
/// `MobileSystemVolume` drives. While it is listened to, the device's volume
/// keys move the media volume.
class WebOSVolumeController implements VolumeController {
  WebOSVolumeController(this._bus);

  static const String _media = "palm://com.palm.audio/media";

  final WebOSBus _bus;
  StreamSubscription<double>? _listener;
  StreamSubscription<Object?>? _keys;

  /// webOS shows its own volume bar for the keys, and none for these calls.
  @override
  bool showSystemUI = false;

  @override
  Future<double> getVolume() async {
    final answer = await _bus.call("$_media/getVolume");
    final level = _level(answer);
    if (level == null) {
      throw MissingPluginException("No webOS volume: ${answer["errorText"]}");
    }
    return level;
  }

  @override
  Future<void> setVolume(double volume) => _bus.call("$_media/setVolume", {
    "volume": (volume.clamp(0.0, 1.0) * 100).round(),
  });

  @override
  StreamSubscription<double> addListener(
    void Function(double)? onData, {
    bool fetchInitialVolume = true,
  }) {
    unawaited(_listener?.cancel());
    unawaited(_keys?.cancel());
    _keys = _bus
        .subscribe("$_media/lockVolumeKeys", {"foregroundApp": true})
        .listen(null);
    return _listener = _bus
        .subscribe("$_media/status")
        .map(_level)
        .where((level) => level != null)
        .cast<double>()
        .listen(onData);
  }

  @override
  Future<void> removeListener() async {
    await _listener?.cancel();
    await _keys?.cancel();
    _listener = null;
    _keys = null;
  }

  /// The media volume cannot be muted apart from its level.
  @override
  Future<bool> isMuted() async => false;

  @override
  Future<void> setMute(bool mute) async {}

  static double? _level(Map<String, Object?> answer) {
    final volume = answer["volume"];
    if (answer["returnValue"] == false || volume is! num) return null;
    return volume / 100;
  }
}
