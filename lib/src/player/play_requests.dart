/// Numbers the requests to play a track, so that a slow load that has been
/// superseded does not start playing.
class PlayRequests {
  int _current = 0;

  /// The request whose track is being loaded, or -1.
  int _loading = -1;

  /// The latest request. A stop takes a number too.
  int get current => _current;

  /// Whether the [current] request's track is still being loaded, and what
  /// plays, if anything, is the track before it.
  bool get isLoading => _loading == _current;

  /// Starts a request, which takes the place of any other, and returns its
  /// number. Its track loads until [loaded].
  int begin() => _loading = ++_current;

  /// Leaves no request current, as playback stops or its track ended.
  void supersede() => _current++;

  /// Whether nothing has taken the place of [request].
  bool isCurrent(int request) => request == _current;

  /// Says that [request] has loaded its track, or failed to. One that is no
  /// longer the latest changes nothing.
  void loaded(int request) {
    if (_loading == request) _loading = -1;
  }
}
