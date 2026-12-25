import "dart:async";

import "package:amped_logging/amped_logging.dart";
import "package:amped_video_cast/amped_video_cast.dart";

import "device_bridge.dart";

/// Keeps the phone from sleeping on a cast: it serves the files and sends the
/// next track, with the screen off too.
class CastKeepAwake {
  CastKeepAwake(this._cast, this._bridge) {
    _cast.addListener(_changed);
    _changed();
  }

  final VideoCastController _cast;
  final DeviceBridge _bridge;
  bool _awake = false;

  void _changed() => _hold(_cast.active || _cast.connecting);

  void _hold(bool awake) {
    if (awake == _awake) return;
    _awake = awake;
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
    _hold(false);
  }
}
