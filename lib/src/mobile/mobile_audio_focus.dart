import "dart:async";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:audio_session/audio_session.dart";
import "package:flutter/widgets.dart";

import "../player/player_state.dart";

/// Shares the phone's sound with other apps: takes it when the player starts,
/// pauses for calls and other players and resumes after a passing one, and
/// pauses when headphones are pulled out. A cast plays on another device, and
/// none of these touch it.
///
/// It also keeps the session set up for music. The volume plugin makes it mix
/// with other apps, at launch and whenever the app comes back, and iOS gives
/// an app that mixes no controls on the lock screen or in Control Center.
class MobileAudioFocus {
  MobileAudioFocus(
    this.player,
    this.session, {
    this.otherAudioPlaying = _systemOtherAudio,
  });

  final PlayerState player;
  final AudioSession session;

  /// Whether another app is making sound.
  final Future<bool> Function() otherAudioPlaying;

  static Future<bool> _systemOtherAudio() async =>
      Platform.isIOS && await AVAudioSession().isOtherAudioPlaying;

  AppLifecycleListener? _lifecycle;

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
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_resumed()));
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
      await session.configure(const AudioSessionConfiguration.music());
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

  /// Sets the session up again on the way back to the app. Doing so stops
  /// other apps' sound, so paused music leaves one that is playing alone.
  Future<void> _resumed() async {
    try {
      if (!player.playing && !(player.paused && !await otherAudioPlaying())) {
        return;
      }
      await session.configure(const AudioSessionConfiguration.music());
    } on Object catch (error) {
      Arcane.log(
        "Could not set up the audio",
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
    _lifecycle?.dispose();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }
}
