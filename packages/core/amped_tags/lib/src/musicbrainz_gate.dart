import "dart:async";
import "dart:collection";

/// Takes the requests to MusicBrainz one at a time, [interval] apart, which
/// is what it allows an address. Those the user asked for go before the
/// background ones.
class MusicBrainzGate {
  MusicBrainzGate({
    this.interval = const Duration(milliseconds: 1100),
    DateTime Function()? now,
    Future<void> Function(Duration)? wait,
  }) : _now = now ?? DateTime.now,
       _wait = wait ?? Future<void>.delayed;

  /// The gate the app's requests share.
  static final MusicBrainzGate shared = MusicBrainzGate();

  /// How long MusicBrainz is left alone between two requests.
  final Duration interval;

  final DateTime Function() _now;
  final Future<void> Function(Duration) _wait;
  final Queue<Future<void> Function()> _foreground = Queue();
  final Queue<Future<void> Function()> _background = Queue();
  DateTime? _last;
  bool _busy = false;

  /// Runs [request] in its turn, and returns what it gives.
  Future<T> run<T>(Future<T> Function() request, {bool background = false}) {
    final done = Completer<T>();
    (background ? _background : _foreground).add(() {
      final result = Future.sync(request);
      done.complete(result);
      // The caller has the failure; the queue only waits for the end.
      return result.then<void>((_) {}, onError: (Object _) {});
    });
    unawaited(_drain());
    return done.future;
  }

  Future<void> _drain() async {
    if (_busy) return;
    _busy = true;
    while (_foreground.isNotEmpty || _background.isNotEmpty) {
      final last = _last;
      if (last != null) {
        final wait = interval - _now().difference(last);
        if (wait > Duration.zero) await _wait(wait);
      }
      // Picked after the wait, so that one asked for meanwhile goes first.
      final queue = _foreground.isNotEmpty ? _foreground : _background;
      await queue.removeFirst()();
      _last = _now();
    }
    _busy = false;
  }
}
