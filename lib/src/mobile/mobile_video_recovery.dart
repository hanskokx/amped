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
  }) {
    _player.addListener(_changed);
    _player.video?.addListener(_changed);
    _changed();
  }

  final PlayerState _player;
  final Future<void> Function() reopen;

  /// How long after a video ends to wait, for the next one to start and for
  /// the session to be free again.
  final Duration delay;

  bool _video = false;
  Timer? _timer;

  void _changed() {
    final video = _player.videoPlaying;
    if (video == _video) return;
    _video = video;
    _timer?.cancel();
    if (!video) _timer = Timer(delay, () => unawaited(_reopen()));
  }

  Future<void> _reopen() async {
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
