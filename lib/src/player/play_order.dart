import "package:amped_logging/amped_logging.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart";

/// Which track comes after which: shuffle, repeat, manual advance and stopping
/// after the current one. The toggles and [repeatValue] notify; an option set
/// by itself does not.
class PlayOrder extends ChangeNotifier {
  /// Goes through the entries of [playlist].
  PlayOrder({required this._playlist});

  static const String _module = "PlayOrder";

  final Playlist _playlist;

  bool _repeat = false;

  /// Whether the next track is a random one.
  bool shuffle = false;

  /// Manual playlist advance (`config_pladv` off): a finished track does
  /// not move on to the next one. With [repeat] on it plays again, which
  /// is the classic player's "repeat track" (PlayQueue.cpp).
  bool manualAdvance = false;

  /// Whether playback stops when the current track ends (Ctrl+V,
  /// `BUTTON4_CTRL`).
  bool stopAfterCurrent = false;

  /// Whether the playlist starts over after its last track, or with
  /// [manualAdvance] the track after its end.
  bool get repeat => _repeat;

  /// The Playlist Editor's `Repeat` as gen_ff's core keeps it: 0 off, 1
  /// the playlist, -1 the track (repeat with manual playlist advance;
  /// Core::getRepeat).
  int get repeatValue => !_repeat
      ? 0
      : manualAdvance
      ? -1
      : 1;

  /// Sets [repeatValue]: 0 turns repeat and manual advance off, a positive
  /// value repeats the playlist and a negative one the track
  /// (Core::setRepeat).
  set repeatValue(int value) {
    final bool repeat = value != 0;
    final bool manualAdvance = value < 0;
    if (repeat == _repeat && manualAdvance == this.manualAdvance) return;
    Arcane.log(
      "Changing what repeats",
      level: Level.debug,
      module: _module,
      method: "repeatValue",
      metadata: {"repeat": "$repeat", "manualAdvance": "$manualAdvance"},
    );
    _repeat = repeat;
    this.manualAdvance = manualAdvance;
    notifyListeners();
  }

  /// Switches [shuffle].
  void toggleShuffle() {
    shuffle = !shuffle;
    _switched("Switching shuffle", "toggleShuffle", isOn: shuffle);
  }

  /// Switches [repeat] alone, as the classic player's `FILE_REPEAT` does.
  void toggleRepeat() {
    _repeat = !_repeat;
    _switched("Switching repeat", "toggleRepeat", isOn: _repeat);
  }

  /// Switches [stopAfterCurrent].
  void toggleStopAfterCurrent() {
    stopAfterCurrent = !stopAfterCurrent;
    _switched(
      "Switching stop after current",
      "toggleStopAfterCurrent",
      isOn: stopAfterCurrent,
    );
  }

  /// The entry to play once the current track ends, or -1 to stop. With
  /// manual advance it is the same track in repeat, or none (PlayQueue.cpp).
  int afterTrack() => manualAdvance
      ? (_repeat ? _playlist.current : -1)
      : _playlist.nextIndex(shuffle: shuffle, repeat: _repeat);

  /// The entry the Next button goes to, the first one after the last; -1 when
  /// the playlist is empty.
  int next() => _playlist.nextIndex(shuffle: shuffle, repeat: true);

  /// The entry the Previous button goes to, the last one before the first; -1
  /// when the playlist is empty.
  int previous() => _playlist.previousIndex(shuffle: shuffle);

  /// The entry [delta] places from the current one, or the first or last when
  /// there are not that many; -1 when the playlist is empty.
  int jump(int delta) => _playlist.isEmpty
      ? -1
      : (_playlist.current + delta).clamp(0, _playlist.length - 1);

  void _switched(
    @mustBeConst String message,
    String method, {
    required bool isOn,
  }) {
    Arcane.log(
      message,
      level: Level.debug,
      module: _module,
      method: method,
      metadata: {"enabled": "$isOn"},
    );
    notifyListeners();
  }
}
