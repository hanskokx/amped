import "package:flutter/foundation.dart";

/// What the visualization draws from: the song that plays, how far along it
/// is and the latest samples. The app implements it over its player.
abstract interface class VisSource implements Listenable {
  /// The current song, whatever the player calls it. Only its identity is
  /// used, to see that another one began.
  Object? get song;

  /// The song's name as the presets show it, or empty when there is none.
  String get title;

  /// How long the song is, in seconds, or 0 when that is not known.
  int get lengthSeconds;

  /// How far along the song is, in seconds.
  int get elapsedSec;

  bool get playing;
  bool get paused;

  /// The latest left and right samples, or null when there are none.
  (Float32List, Float32List)? get samples;

  /// Starts and stops the audio engine's capture of the samples.
  void startCapture();
  void stopCapture();
}
