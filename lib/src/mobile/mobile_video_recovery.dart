import "dart:async";

import "package:amped_logging/amped_logging.dart";

import "../player/player_state.dart";

/// On an iPhone, a video takes the audio session over and leaves the music
/// output silent; this opens the output again after one ends.
class MobileVideoRecovery {
  MobileVideoRecovery(
    this._player, {
    required this.reopen,
    this.delay = const Duration(seconds: 1),
    bool Function()? sounding,
  }) : _sounding = sounding ?? (() => _player.playing) {
    _player.addListener(_changed);
    _player.video?.addListener(_changed);
    _changed();
  }

  final PlayerState _player;
  final Future<void> Function() reopen;

  /// How long after a video ends to wait, for the next one to start and for
  /// the session to be free again.
  final Duration delay;

  /// Whether Amped is making sound now. Opening the output takes the sound
  /// from other apps, so until it does, opening waits.
  final bool Function() _sounding;

  bool _video = false;
  bool _silent = false;
  Timer? _timer;

  void _changed() {
    final video = _player.videoPlaying;
    if (video == _video) {
      if (_silent && !video && _sounding()) unawaited(_reopen());
      return;
    }
    _video = video;
    _silent = false;
    _timer?.cancel();
    if (video) return;
    _timer = Timer(delay, () {
      if (_sounding()) {
        unawaited(_reopen());
      } else {
        _silent = true;
      }
    });
  }

  Future<void> _reopen() async {
    _silent = false;
    try {
      await reopen();
    } on Object catch (error) {
      Arcane.log(
        "Could not open the sound output again",
        level: Level.warning,
        module: "MobileVideoRecovery",
        metadata: {"error": "$error"},
      );
    }
  }

  void dispose() {
    _player.removeListener(_changed);
    _player.video?.removeListener(_changed);
    _timer?.cancel();
  }
}
