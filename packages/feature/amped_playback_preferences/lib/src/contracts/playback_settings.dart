import "package:flutter/foundation.dart";

/// What the Audio page reads and changes: whether podcasts and audiobooks
/// pick up where they were left off without asking, whether tracks crossfade
/// into each other, and whether the time display counts down. Notifies on a
/// change.
abstract interface class PlaybackSettings implements Listenable {
  bool get autoResume;
  bool get crossfade;
  bool get timeRemaining;

  void setAutoResume(bool value);
  void setCrossfade(bool value);
  void setTimeRemaining(bool value);
}
