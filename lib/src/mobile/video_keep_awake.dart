import "dart:async";

import "package:amped_logging/amped_logging.dart";

import "../player/player_state.dart";

/// Keeps the screen on while a video plays on it.
class VideoKeepAwake {
  VideoKeepAwake(this._player, {required this.setAwake}) {
    _player.addListener(_changed);
    _player.video?.addListener(_changed);
    _changed();
  }

  final PlayerState _player;

  /// Tells the system to hold the screen on, or to let it sleep.
  final Future<void> Function(bool awake) setAwake;

  bool _awake = false;

  void _changed() => _hold(
    _player.videoPlaying && _player.playing && !_player.casting,
  );

  void _hold(bool awake) {
    if (awake == _awake) return;
    _awake = awake;
    unawaited(_tell(awake));
  }

  Future<void> _tell(bool awake) async {
    try {
      await setAwake(awake);
    } on Object catch (error) {
      Arcane.log(
        "Could not keep the screen on for a video",
        level: Level.warning,
        module: "VideoKeepAwake",
        metadata: {"awake": awake, "error": "$error"},
      );
    }
  }

  void dispose() {
    _player.removeListener(_changed);
    _player.video?.removeListener(_changed);
    _hold(false);
  }
}
