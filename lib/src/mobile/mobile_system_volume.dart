import "dart:async";

import "package:amped_logging/amped_logging.dart";
import "package:volume_controller/volume_controller.dart";

import "../player/player_state.dart";

/// Keeps the player's volume slider and the phone's volume in step: the
/// slider shows the system level, follows the hardware buttons, and moves
/// the system level when dragged.
class MobileSystemVolume {
  MobileSystemVolume(this.player, {VolumeController? controller})
    : _controller = controller ?? VolumeController.instance;

  final PlayerState player;
  final VolumeController _controller;

  Future<void> start() async {
    // The system's own volume panel appears for the buttons; a drag on the
    // slider needs none.
    _controller.showSystemUI = false;
    player.followsSystemVolume = true;
    player.onVolumeSet = _set;
    _controller.addListener(player.systemVolumeChanged);
  }

  void _set(double level) {
    unawaited(
      _controller.setVolume(level).catchError((Object error) {
        Arcane.log(
          "Could not set the system volume",
          metadata: {"error": "$error"},
          level: Level.warning,
          module: "MobileSystemVolume",
        );
      }),
    );
  }

  Future<void> dispose() async {
    player.followsSystemVolume = false;
    player.onVolumeSet = null;
    await _controller.removeListener();
  }
}
