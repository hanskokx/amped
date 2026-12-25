import "dart:async";

import "package:amped_logging/amped_logging.dart";
import "package:audio_session/audio_session.dart";

import "../player/player_state.dart";

/// Shares the phone's sound with other apps: takes it when the player starts,
/// pauses for calls and other players and resumes after a passing one, and
/// pauses when headphones are pulled out. A cast plays on another device, and
/// none of these touch it.
class MobileAudioFocus {
  MobileAudioFocus(this.player, this.session);

  final PlayerState player;
  final AudioSession session;

  final List<StreamSubscription<Object?>> _subscriptions = [];

  /// Whether an interruption paused the player. A begin event does not always
  /// say whether the interruption will pass -- iOS reports it as
  /// [AudioInterruptionType.unknown] there -- so the begin only records that
  /// an interruption paused the music; the end event decides whether to go on.
  bool _pausedByInterruption = false;
  bool _wasPlaying = false;

  Future<void> start() async {
    await session.configure(const AudioSessionConfiguration.music());
    _subscriptions.addAll([
      session.interruptionEventStream.listen(interrupted),
      session.becomingNoisyEventStream.listen((_) => unplugged()),
    ]);
    player.addListener(_playerChanged);
    _playerChanged();
  }

  void _playerChanged() {
    final playing = player.playing;
    if (playing == _wasPlaying) return;
    _wasPlaying = playing;
    if (playing) unawaited(_take());
  }

  Future<void> _take() async {
    try {
      // Refused during a call, for one.
      if (!await session.setActive(true) && player.playing && !player.casting) {
        player.pause();
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not take the audio",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "MobileAudioFocus",
      );
    }
  }

  void interrupted(AudioInterruptionEvent event) {
    // The system lowers the volume for a passing sound by itself.
    if (event.type == AudioInterruptionType.duck) return;
    if (player.casting) {
      _pausedByInterruption = false;
      return;
    }
    if (event.begin) {
      if (player.playing) {
        _pausedByInterruption = true;
        player.pause();
      }
      return;
    }
    final resume =
        _pausedByInterruption && event.type == AudioInterruptionType.pause;
    _pausedByInterruption = false;
    if (resume && player.paused) player.togglePlay();
  }

  void unplugged() {
    _pausedByInterruption = false;
    if (player.playing && !player.casting) player.pause();
  }

  Future<void> dispose() async {
    player.removeListener(_playerChanged);
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }
}
