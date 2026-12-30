import "package:amped_logging/amped_logging.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/foundation.dart";

import "playback_outputs.dart";

/// The volume slider: moves the level of what plays, here or on a device, and
/// follows the system's and the device's own. A change notifies.
class VolumeControl extends ChangeNotifier {
  /// Moves the level of [outputs], and follows the device they cast to.
  VolumeControl({required this._outputs}) {
    _outputs.castChanges.addListener(_followCast);
  }

  static const String _module = "VolumeControl";

  final PlaybackOutputs _outputs;

  int _volume = 200;

  /// The volume from before a cast, while [volume] is the device's.
  int? _beforeCast;

  /// The volume before muting.
  int _beforeMute = 200;

  /// 0..255, volume.bmp row index maps `volume * 27 / 255`. While casting it is
  /// the device's level; the one from before comes back when the cast ends.
  int get volume => _volume;

  /// Whether the volume is all the way down.
  bool get muted => _volume == 0;

  /// Whether [volume] mirrors the device's own volume, as on a phone. The
  /// sound is then left at full here: the system applies the level, and
  /// scaling it again would make the slider quieter than the buttons.
  bool followsSystemVolume = false;

  /// Called with the new level (0..1) when the slider moves, to pass it on
  /// to the system volume.
  void Function(double level)? onVolumeSet;

  /// How loud the engines here play, 0..1.
  double get localGain => followsSystemVolume ? 1 : _level;

  /// [volume] as 0..1.
  double get _level => _volume / 255;

  /// Sets [volume] to [value], clamped to its scale.
  void set(int value) {
    if (_outputs.casting) _beforeCast ??= _volume;
    _volume = value.clamp(0, 255);
    _outputs.setVolume(localGain);
    _outputs.cast?.setVolume(_level);
    onVolumeSet?.call(_level);
    notifyListeners();
  }

  /// Up/Down arrows (`VOLUMEUP`/`DOWN`): about 2% per press.
  void by(int delta) => set(_volume + delta);

  /// Mutes, or brings back the volume from before.
  void toggleMute() {
    if (_volume > 0) {
      _log("Muting", "toggleMute");
      _beforeMute = _volume;
      set(0);
    } else {
      _log("Bringing back the volume from before muting", "toggleMute");
      set(_beforeMute);
    }
  }

  /// Takes a [level] (0..1) the system volume changed to, without sending it
  /// back to the system.
  void systemChanged(double level) {
    final int value = (level.clamp(0.0, 1.0) * 255).round();
    if (value == _volume) return;
    if (_outputs.casting) _beforeCast ??= _volume;
    _volume = value;
    _outputs.cast?.setVolume(_level);
    notifyListeners();
  }

  /// Fades the engines here to silence over a second, for as long as it
  /// [isWanted]. [volume] stays as it is.
  Future<void> fadeOut({required bool Function() isWanted}) async {
    _log("Fading out", "fadeOut");
    const int steps = 20;
    for (int i = steps - 1; i >= 0; i--) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (!isWanted()) return;
      _outputs.setVolume(localGain * i / steps);
    }
  }

  /// While casting, [volume] is the device's level; the volume from before
  /// comes back when the cast ends.
  void _followCast() {
    final VideoCast? cast = _outputs.cast;
    if (cast != null && cast.active) {
      final double? level = cast.volume;
      if (level == null) return;
      if (_beforeCast == null) {
        _log("Following the volume of the cast device", "_followCast");
      }
      _beforeCast ??= _volume;
      _apply((level * 255).round());
    } else if (cast == null || !(cast.connecting || cast.switching)) {
      final int? before = _beforeCast;
      if (before == null) return;
      _log("Bringing back the volume from before the cast", "_followCast");
      _beforeCast = null;
      _apply(before);
    }
  }

  /// Takes [value] here and as the system volume, sending the device nothing.
  void _apply(int value) {
    if (value == _volume) return;
    _volume = value;
    _outputs.setVolume(localGain);
    onVolumeSet?.call(_level);
    notifyListeners();
  }

  void _log(@mustBeConst String message, String method) => Arcane.log(
    message,
    level: Level.debug,
    module: _module,
    method: method,
  );

  @override
  void dispose() {
    _outputs.castChanges.removeListener(_followCast);
    super.dispose();
  }
}
