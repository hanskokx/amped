import "package:flutter/foundation.dart";

/// What the Playback page reads and changes: whether podcasts and audiobooks
/// pick up where they were left off without asking. Notifies on a change.
abstract interface class PlaybackSettings implements Listenable {
  bool get autoResume;

  void setAutoResume(bool value);
}
