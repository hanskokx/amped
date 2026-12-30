import "dart:async";

import "package:amped_logging/amped_logging.dart";
import "package:flutter/services.dart";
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

  /// How many levels set here the system has yet to take.
  int _setting = 0;

  /// What the system made of the last level set here, which it rounds to its
  /// steps.
  double? _echo;

  /// Counts the levels set, so that an older one does not outlast a newer.
  int _sets = 0;

  /// Levels a step or less from an end, the smallest first; phones have
  /// different numbers of steps.
  static const List<double> _steps = [0.01, 0.02, 0.04, 0.07, 0.15];

  /// Does nothing where the system has no volume to give.
  Future<void> start() async {
    try {
      await _controller.getVolume();
    } on MissingPluginException {
      return;
    }
    // The system's own volume panel appears for the buttons; a drag on the
    // slider needs none.
    _controller.showSystemUI = false;
    player.followsSystemVolume = true;
    player.onVolumeSet = _set;
    _controller.addListener(_changed);
  }

  /// The app's own changes are not reported back to the player, which would
  /// pass the rounded level on to a cast device.
  void _changed(double level) {
    if (_setting > 0) return;
    final echo = _echo;
    if (echo != null && (level - echo).abs() < 0.001) return;
    _echo = null;
    player.systemVolumeChanged(level);
  }

  void _set(double level) => unawaited(_apply(level));

  Future<void> _apply(double level) async {
    final set = ++_sets;
    _setting++;
    try {
      await _controller.setVolume(level);
      var taken = await _controller.getVolume();
      // A phone left at an end reports nothing for the button that points past
      // it, and a cast device short of that end could not be brought there.
      final end = taken == 0 && level > 0
          ? 0.0
          : taken == 1 && level < 1
          ? 1.0
          : null;
      if (end != null && player.casting) {
        for (final step in _steps) {
          if (set != _sets || taken != end) break;
          await _controller.setVolume(end == 0 ? step : 1 - step);
          taken = await _controller.getVolume();
        }
      }
      _echo = taken;
    } on Object catch (error) {
      Arcane.log(
        "Could not set the system volume",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileSystemVolume",
      );
    } finally {
      _setting--;
    }
  }

  Future<void> dispose() async {
    player.followsSystemVolume = false;
    player.onVolumeSet = null;
    await _controller.removeListener();
  }
}
