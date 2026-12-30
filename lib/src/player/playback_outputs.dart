import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/foundation.dart";

import "audio_engine.dart";
import "video_engine.dart";

/// What the sound and the picture come out of: the two engines on this
/// machine, and the device a track is cast to. Notifies when the speed changes.
class PlaybackOutputs extends ChangeNotifier {
  /// Plays through [audio] and, where there is one, [video]. Both stay the
  /// caller's to dispose of.
  PlaybackOutputs({required this.audio, required this.video});

  /// The playback speeds the slider snaps to.
  static const List<double> speeds = [0.5, 1, 1.2, 1.5, 1.7, 2, 3];

  /// Plays the tracks that are only sound.
  final AudioEngine audio;

  /// Draws video files' pictures; null when video is not available, and
  /// video files then do not play.
  final VideoEngine? video;

  final _CastChanges _castChanges = _CastChanges();
  VideoCast? _cast;
  double _speed = 1;

  /// Whether what the video engine was last given is sound with no picture,
  /// such as an audiobook.
  final ValueNotifier<bool> videoSoundOnly = ValueNotifier(false);

  /// The device the video plays on, when it is sent to one (Chromecast).
  /// While it [VideoCast.active], the video here is paused and the
  /// controls act on the device.
  VideoCast? get cast => _cast;
  set cast(VideoCast? value) {
    _cast?.removeListener(_castChanges.tell);
    _cast = value;
    value?.addListener(_castChanges.tell);
    _castChanges.tell();
  }

  /// Notifies when [cast] is set, and when the device itself notifies.
  Listenable get castChanges => _castChanges;

  /// Whether the video plays on a device, or is moving between two.
  bool get casting => (cast?.active ?? false) || (cast?.switching ?? false);

  /// Whether the video engine plays the track.
  bool get onVideo => video?.active ?? false;

  /// How far the track is. While casting, the device's clock is the one that
  /// runs.
  Duration get position {
    final VideoCast? cast = _cast;
    if (cast != null && casting) return cast.position;
    final VideoEngine? video = this.video;
    return video != null && video.active ? video.position : audio.position;
  }

  /// The playback rate, one of [speeds]; 1 is normal.
  double get speed => _speed;

  /// Pauses or resumes the track. While casting only the device plays it, and
  /// the engines here stay paused.
  void setPaused(bool paused) {
    audio.setPaused(paused || casting);
    video?.setPaused(paused || casting);
    _cast?.setPaused(paused);
  }

  /// Seeks to [target], on the device too.
  void seek(Duration target) {
    audio.seek(target);
    video?.seek(target);
    _cast?.seek(target);
  }

  /// Sets the volume of the engines here to [gain], 0..1. The device has a
  /// level of its own.
  void setVolume(double gain) {
    audio.setVolume(gain);
    video?.setVolume(gain);
  }

  /// Plays at the entry of [speeds] closest to [value].
  void setSpeed(double value) {
    _speed = speeds.reduce(
      (a, b) => (a - value).abs() <= (b - value).abs() ? a : b,
    );
    audio.setSpeed(_speed);
    video?.setSpeed(_speed);
    notifyListeners();
  }

  /// Starts taking [visualizationSamples].
  void startVisualization() => audio.startVisualization();

  /// Stops taking [visualizationSamples].
  void stopVisualization() => audio.stopVisualization();

  /// What the audio engine plays now, for a visualization to draw; null when
  /// there is nothing to draw.
  (Float32List, Float32List)? get visualizationSamples =>
      audio.visualizationSamples;

  @override
  void dispose() {
    _cast?.removeListener(_castChanges.tell);
    _castChanges.dispose();
    videoSoundOnly.dispose();
    super.dispose();
  }
}

/// Tells of the changes of whatever device is the cast's.
class _CastChanges extends ChangeNotifier {
  /// Tells the listeners.
  void tell() => notifyListeners();
}
