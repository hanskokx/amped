import "dart:async";

import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart";

import "playback_outputs.dart";

/// How far the current track is, as the seek bar and the elapsed time show it,
/// and seeking in it. Notifies when what is shown changes.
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

  /// 0..256 seek position, posbar thumb maps directly.
  int get position => _position;

  /// The elapsed time of the current track, in whole seconds. Setting it
  /// neither notifies nor moves [position].
  int elapsedSec = 0;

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
    final Duration? total = _playlist.currentEntry?.duration;
    final int seconds = elapsed.inSeconds;
    final int position = total == null || total.inMilliseconds == 0
        ? 0
        : _positionOf(elapsed, total);
    if (seconds == elapsedSec && position == _position) return false;
    elapsedSec = seconds;
    _position = position;
    notifyListeners();
    return true;
  }

  /// Shows the start of a track, without notifying.
  void reset() {
    _position = 0;
    elapsedSec = 0;
  }

  /// Shows a track that is [length] long as already at [at], without
  /// notifying.
  void resumedAt(Duration at, Duration length) {
    elapsedSec = at.inSeconds;
    _position = _positionOf(at, length);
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
    elapsedSec = target.inSeconds;
  }

  static int _positionOf(Duration at, Duration length) =>
      (at.inMilliseconds * 256 ~/ length.inMilliseconds).clamp(0, 256);

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
