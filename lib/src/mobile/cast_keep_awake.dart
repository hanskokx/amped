import "dart:async";

import "package:amped_logging/amped_logging.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/foundation.dart";

import "device_bridge.dart";

/// Keeps the phone from sleeping on a cast: it serves the files and sends the
/// next track, with the screen off too where the system allows that.
class CastKeepAwake {
  CastKeepAwake(this._cast, this._bridge, {this.pausedLimit}) {
    _cast.addListener(_changed);
    _changed();
  }

  final VideoCastController _cast;
  final DeviceBridge _bridge;

  /// How long a cast left paused holds the phone awake; null for as long as
  /// the cast lasts.
  final Duration? pausedLimit;

  /// Whether the phone is being held awake.
  ValueListenable<bool> get awake => _awake;
  final ValueNotifier<bool> _awake = ValueNotifier(false);

  /// Whether a cast is on or being started, held awake or not.
  ValueListenable<bool> get casting => _casting;
  final ValueNotifier<bool> _casting = ValueNotifier(false);

  Timer? _paused;
  bool _pausedTooLong = false;

  void _changed() {
    final on = _cast.active || _cast.connecting;
    final limit = pausedLimit;
    _casting.value = on;
    if (!on || limit == null || !_cast.paused) {
      _paused?.cancel();
      _paused = null;
      _pausedTooLong = false;
      _hold(on);
      return;
    }
    if (_pausedTooLong) return;
    _paused ??= Timer(limit, () {
      _pausedTooLong = true;
      _hold(false);
    });
    _hold(true);
  }

  void _hold(bool awake) {
    if (awake == _awake.value) return;
    _awake.value = awake;
    unawaited(_tell(awake));
  }

  Future<void> _tell(bool awake) async {
    try {
      await _bridge.setCastAwake(awake);
    } on Object catch (error) {
      Arcane.log(
        "Could not keep the phone awake for a cast",
        level: Level.warning,
        module: "CastKeepAwake",
        metadata: {"awake": awake, "error": "$error"},
      );
    }
  }

  void dispose() {
    _cast.removeListener(_changed);
    _paused?.cancel();
    _hold(false);
  }
}
