/// How long ago the playing song started, for the title that a visualization
/// shows when one does. The player counts whole seconds, so this runs a clock
/// of its own beside them.
class VisSongClock {
  Object? _song;
  String _title = "";

  /// The position the song started at: 0, or where a stream named a new one.
  int _start = 0;
  double _age = 0;
  Duration? _last;

  /// The longest without a [update] before what changed in it is old news.
  static const Duration _gap = Duration(seconds: 2);

  /// The age in seconds of [song] (null when there is none), called [title],
  /// [position] seconds in at the time [now]. Infinite when stopped.
  double update({
    required Object? song,
    required String title,
    required int position,
    required bool playing,
    required bool paused,
    required Duration now,
  }) {
    if (song == null || !(playing || paused)) {
      // The next play starts the song anew.
      _song = null;
      _last = null;
      return double.infinity;
    }
    final last = _last;
    _last = now;
    final unseen = last == null || now - last > _gap;
    if (!identical(song, _song) || (unseen && title != _title)) {
      _song = song;
      _start = 0;
      _age = position.toDouble();
    } else if (title != _title) {
      // A stream went on to its next song.
      _start = position;
      _age = 0;
    } else if (!paused && last != null) {
      _age += (now - last).inMicroseconds / Duration.microsecondsPerSecond;
    }
    _title = title;
    // A seek back to before the start is to the beginning of the song.
    if (position < _start) _start = 0;
    // The position, in whole seconds, says where the age must be: a seek or
    // a repeat moves it.
    final counted = (position - _start).toDouble();
    if (_age < counted - 0.5 || _age > counted + 1.5) _age = counted;
    return _age;
  }
}
