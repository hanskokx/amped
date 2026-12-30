import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";

import "play_requests.dart";
import "playback_outputs.dart";

/// Tells the app how far the user is in a track that keeps its place, and when
/// a track has been played enough to count.
class ProgressTracker {
  /// Follows the current entry of [playlist], which [outputs] play for the
  /// latest of [requests].
  ProgressTracker({
    required this._playlist,
    required this._outputs,
    required this._requests,
  });

  static const String _module = "ProgressTracker";

  /// The most that is played of a track before it counts as played.
  static const Duration playCountCap = Duration(minutes: 4);

  /// How often the progress is reported while a track plays.
  static const Duration progressInterval = Duration(seconds: 15);

  final Playlist _playlist;
  final PlaybackOutputs _outputs;
  final PlayRequests _requests;

  /// Told where the user is in a track that keeps its place: one of a remote
  /// source (a podcast episode), or a local file that [keepsPlace] names. That
  /// is now and then while it plays, and when it stops, pauses, is skipped or
  /// ends. Set by the app, which keeps and sends it on.
  void Function(
    PlaylistEntry entry,
    Duration position,
    Duration length, {
    required bool finished,
  })?
  progressReporter;

  /// Told when the current track has been played enough to count as a play:
  /// half of it, or [playCountCap] of it, or all of it. Set by the app,
  /// which keeps the play counts. Never told twice for one start of a track.
  void Function(PlaylistEntry entry)? playCounter;

  /// Whether the local file at a location keeps its place, as a source's
  /// track does: an audiobook or a podcast episode of a local folder.
  bool Function(String location)? keepsPlace;

  /// The entry that started last, and the request that started it. Until
  /// another one starts, the position is this one's.
  PlaylistEntry? _started;
  int _startedRequest = -1;

  /// The play request that was already counted.
  int _countedRequest = -1;

  /// How far playback was when progress was last reported.
  Duration _lastReported = Duration.zero;

  /// Whether the current track already ended: nothing is reported after that.
  bool _ended = false;

  /// Whether [elapsed] of a [total] long track is enough to count it.
  static bool playedEnough(Duration elapsed, Duration total) {
    final Duration threshold = total ~/ 2;
    return elapsed >= (threshold < playCountCap ? threshold : playCountCap);
  }

  /// Whether [entry] keeps its place.
  bool keeps(PlaylistEntry entry) =>
      entry.isSource || (keepsPlace?.call(entry.location) ?? false);

  /// Whether playback is far enough from the place last reported, at [elapsed],
  /// to report it again. A jump back counts too.
  bool due(Duration elapsed) =>
      (elapsed - _lastReported).abs() >= progressInterval;

  /// Starts over for [entry], which the current request plays from its
  /// beginning.
  void trackStarted(PlaylistEntry entry) {
    _started = entry;
    _startedRequest = _requests.current;
    _ended = false;
    _lastReported = Duration.zero;
  }

  /// Takes [at], where the track goes on, as reported.
  void resumedAt(Duration at) => _lastReported = at;

  /// Reports the current track's progress when it keeps its place: [at] (where
  /// it plays by default), or the whole track when [finished]. A track that is
  /// still loading, or that could not be played, has no place to report.
  void report({Duration? at, bool finished = false}) {
    final PlaylistEntry? entry = _playlist.currentEntry;
    final Duration? length = entry?.duration;
    final report = progressReporter;
    if (entry == null ||
        report == null ||
        !keeps(entry) ||
        length == null ||
        length <= Duration.zero ||
        // The position is that of the track before it.
        !identical(entry, _started) ||
        !_requests.isCurrent(_startedRequest) ||
        (_ended && !finished)) {
      return;
    }
    final Duration place = finished ? length : (at ?? _outputs.position);
    _lastReported = place;
    if (finished) _ended = true;
    report(entry, place, length, finished: finished);
  }

  /// Counts the current track as played, once per start. Streams (no known
  /// length) are not counted.
  void countPlay() {
    if (_requests.isCurrent(_countedRequest)) return;
    final PlaylistEntry? entry = _playlist.currentEntry;
    final Duration? length = entry?.duration;
    if (entry == null || length == null || length <= Duration.zero) return;
    Arcane.log(
      "Counting the track as played",
      level: Level.debug,
      module: _module,
      method: "countPlay",
    );
    _countedRequest = _requests.current;
    playCounter?.call(entry);
  }
}
