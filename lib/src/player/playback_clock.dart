import "dart:async";

import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart";

import "playback_outputs.dart";

/// How far the current track is, as the seek bar and the elapsed time show it,
/// and seeking in it. Notifies when what is shown changes.
///
/// Next to the track's own seconds it counts the real (wall-clock) seconds
/// the track has taken, integrated from the file position over the playback
/// speed; the time displays pick the two by the actual-time setting.
class PlaybackClock extends ChangeNotifier {
  /// Shows how far [outputs] are in the current entry of [playlist]. Once
  /// started it ticks every [interval].
  PlaybackClock({
    required this._playlist,
    required this._outputs,
    this._interval = const Duration(milliseconds: 250),
  });

  /// How far the position may run past the track length before the track
  /// counts as finished although SoLoud has not said so.
  ///
  /// SoLoud streams MP3s from disk and only ends the voice once it has
  /// decoded as many frames as it counted when opening the file. When the
  /// decoder delivers fewer (for example LAME files whose encoder padding
  /// gets trimmed while streaming), the voice never ends: it plays silence
  /// and its position keeps counting up. Seeking resynchronizes the count,
  /// which is why such tracks do end after a seek.
  static const Duration overrunGrace = Duration(milliseconds: 500);

  final Playlist _playlist;
  final PlaybackOutputs _outputs;
  final Duration _interval;

  Timer? _ticker;
  int _position = 0;
  int _elapsedSec = 0;

  /// The real (wall-clock) seconds the track has taken while it played,
  /// integrated from the file position over the playback speed; equals the
  /// track's own seconds at normal speed.
  double _realSec = 0;

  /// The file seconds [_realSec] was last integrated up to.
  double _lastFileSec = 0;

  /// 0..256 seek position, posbar thumb maps directly.
  int get position => _position;

  /// The elapsed time of the current track, in whole seconds. Setting it
  /// neither notifies nor moves [position], and moves the real count by the
  /// same jump at the current speed.
  int get elapsedSec => _elapsedSec;

  set elapsedSec(int value) {
    _elapsedSec = value;
    _reanchorTo(value.toDouble());
  }

  /// The real (wall-clock) seconds the track has taken, however fast or slow
  /// it played; whole seconds as the time displays show them.
  double get realSec => _realSec;

  /// Whether a track that is [total] long should have ended before [elapsed].
  /// One with no known length never has.
  static bool hasOverrun(Duration elapsed, Duration total) =>
      total > Duration.zero && elapsed >= total + overrunGrace;

  /// Calls [onTick] now and then until [stop], in place of what an earlier
  /// call asked for.
  void start(void Function() onTick) {
    _ticker?.cancel();
    _ticker = Timer.periodic(_interval, (_) => onTick());
  }

  /// Stops ticking.
  void stop() {
    _ticker?.cancel();
    _ticker = null;
  }

  /// Shows the track as [elapsed] along. Returns whether that changed what is
  /// shown; only then it notifies.
  bool show(Duration elapsed) {
    // The real count runs on the file position over the speed, so a track at
    // 2x takes half the real time; a pause stops the ticking and adds
    // nothing, and a position that jumped back without a seek only re-anchors.
    final double fileSec = elapsed.inMilliseconds / 1000.0;
    final double speed = _outputs.speed;
    if (speed > 0 && fileSec > _lastFileSec) {
      _realSec += (fileSec - _lastFileSec) / speed;
    }
    _lastFileSec = fileSec;
    final Duration? total = _playlist.currentEntry?.duration;
    final int seconds = elapsed.inSeconds;
    final int position = total == null || total.inMilliseconds == 0
        ? 0
        : _positionOf(elapsed, total);
    if (seconds == _elapsedSec && position == _position) return false;
    _elapsedSec = seconds;
    _position = position;
    notifyListeners();
    return true;
  }

  /// Shows the start of a track, without notifying.
  void reset() {
    _position = 0;
    _elapsedSec = 0;
    _realSec = 0;
    _lastFileSec = 0;
  }

  /// Shows a track that is [length] long as already at [at], without
  /// notifying. The real count starts at the real time [at] stands for at
  /// the current speed, so it adds up with the time left.
  void resumedAt(Duration at, Duration length) {
    _elapsedSec = at.inSeconds;
    _position = _positionOf(at, length);
    final double fileSec = at.inMilliseconds / 1000.0;
    final double speed = _outputs.speed;
    _realSec = speed > 0 ? fileSec / speed : fileSec;
    _lastFileSec = fileSec;
  }

  /// Left/Right arrows (`FFWD5S`/`REW5S`): seeks by [delta] in a track that
  /// [isActive], playing or paused.
  void seekBy(Duration delta, {required bool isActive}) {
    if (isActive) seekTo(Duration(seconds: elapsedSec) + delta);
  }

  /// Seeks the current track to [at], as far as its length allows. The
  /// position bar's 256 steps are minutes apart on a long audiobook, so the
  /// engines are given the exact time.
  void seekTo(Duration at) {
    final Duration? total = _playlist.currentEntry?.duration;
    if (total == null || total <= Duration.zero) return;
    final Duration target = at < Duration.zero
        ? Duration.zero
        : at > total
        ? total
        : at;
    _position = _positionOf(target, total);
    _seekOutputs(target);
    notifyListeners();
  }

  /// Seeks to [value] (0..256 of the track).
  void setSeek(int value) {
    _position = value.clamp(0, 256);
    final Duration? total = _playlist.currentEntry?.duration;
    if (total != null) _seekOutputs(total * (_position / 256));
    notifyListeners();
  }

  void _seekOutputs(Duration target) {
    _outputs.seek(target);
    _elapsedSec = target.inSeconds;
    _reanchorTo(target.inMilliseconds / 1000.0);
  }

  /// Moves the real count by the jump from where it was anchored to
  /// [fileSec] file seconds, at the current speed, and anchors it to [fileSec].
  void _reanchorTo(double fileSec) {
    final double speed = _outputs.speed;
    if (speed > 0) _realSec += (fileSec - _lastFileSec) / speed;
    _lastFileSec = fileSec;
  }

  static int _positionOf(Duration at, Duration length) =>
      (at.inMilliseconds * 256 ~/ length.inMilliseconds).clamp(0, 256);

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
