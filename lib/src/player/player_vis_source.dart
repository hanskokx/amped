import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/foundation.dart";

import "player_state.dart";

/// What the visualization draws from, taken from the [player].
class PlayerVisSource extends ChangeNotifier implements VisSource {
  /// Follows [player].
  PlayerVisSource(this.player) {
    player.addListener(notifyListeners);
  }

  /// The player whose track is drawn.
  final PlayerState player;

  @override
  Object? get song => player.playlist.currentEntry;

  @override
  String get title => player.playlist.currentEntry?.playingTitle ?? "";

  @override
  int get lengthSeconds =>
      player.playlist.currentEntry?.duration?.inSeconds ?? 0;

  @override
  int get elapsedSec => player.elapsedSec;

  @override
  bool get playing => player.playing;

  @override
  bool get paused => player.paused;

  @override
  (Float32List, Float32List)? get samples => player.engine.visualizationSamples;

  @override
  void startCapture() => player.engine.startVisualization();

  @override
  void stopCapture() => player.engine.stopVisualization();

  @override
  void dispose() {
    player.removeListener(notifyListeners);
    super.dispose();
  }
}
