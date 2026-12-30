import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/video_engine.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/foundation.dart";

/// An audio engine that makes no sound and writes down what it is told.
class QuietAudio extends AudioEngine {
  final List<String> calls = [];
  final List<double> volumes = [];

  @override
  Duration position = Duration.zero;

  @override
  (Float32List, Float32List)? visualizationSamples;

  @override
  void setPaused(bool paused) => calls.add("paused $paused");

  @override
  void seek(Duration position) => calls.add("seek ${position.inSeconds}");

  @override
  void setVolume(double volume) => volumes.add(volume);

  @override
  void setSpeed(double speed) => calls.add("speed $speed");

  @override
  void startVisualization() => calls.add("start visualization");

  @override
  void stopVisualization() => calls.add("stop visualization");
}

/// A video engine that shows nothing and writes down what it is told.
class QuietVideo extends ChangeNotifier implements VideoEngine {
  final List<String> calls = [];
  final List<double> volumes = [];

  @override
  bool active = false;

  @override
  Duration position = Duration.zero;

  @override
  void setPaused(bool paused) => calls.add("paused $paused");

  @override
  void seek(Duration position) => calls.add("seek ${position.inSeconds}");

  @override
  void setVolume(double volume) => volumes.add(volume);

  @override
  void setSpeed(double speed) => calls.add("speed $speed");

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A cast device that writes down what it is told.
class QuietDevice extends VideoCast {
  final List<String> calls = [];
  final List<double> volumes = [];

  @override
  bool active = true;

  @override
  bool connecting = false;

  @override
  bool switching = false;

  @override
  bool paused = false;

  @override
  Duration position = Duration.zero;

  /// The device's own level, 0..1.
  @override
  double? volume;

  /// Whether anything still follows the device.
  bool get isFollowed => hasListeners;

  /// Tells the listeners of a change, as the device does.
  void report() => notifyListeners();

  @override
  void hold() => calls.add("hold");

  @override
  void setPaused(bool paused) => calls.add("paused $paused");

  @override
  void seek(Duration position) => calls.add("seek ${position.inSeconds}");

  @override
  void setVolume(double volume) => volumes.add(volume);

  @override
  Future<void> stop({bool silent = false}) async => calls.add("stop");
}
