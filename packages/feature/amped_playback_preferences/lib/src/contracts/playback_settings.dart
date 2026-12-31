import "package:flutter/foundation.dart";

/// What the Audio page reads and changes: whether podcasts and audiobooks
/// pick up where they were left off without asking, whether tracks crossfade
/// into each other, whether changing the speed keeps the pitch, whether the
/// time display counts down, and whether it counts real seconds. Notifies on
/// a change.
abstract interface class PlaybackSettings implements Listenable {
  bool get autoResume;
  bool get crossfade;
  bool get keepPitch;
  bool get timeRemaining;
  bool get actualTime;

  void setAutoResume(bool value);
  void setCrossfade(bool value);
  void setKeepPitch(bool value);
  void setTimeRemaining(bool value);
  void setActualTime(bool value);
}
