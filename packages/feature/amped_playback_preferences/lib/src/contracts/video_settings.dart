import "package:flutter/foundation.dart";

/// What the Video page reads and changes: whether a video picks up where it
/// was left off without asking, when the Video window opens and closes by
/// itself, and whether closing it stops the video. Notifies when any of it
/// changes.
abstract interface class VideoSettings implements Listenable {
  bool get videoAutoResume;
  bool get videoAutoOpen;
  bool get videoAutoClose;
  bool get videoStopOnClose;

  void setVideoAutoResume(bool value);
  void setVideoAutoOpen(bool value);
  void setVideoAutoClose(bool value);
  void setVideoStopOnClose(bool value);
}
