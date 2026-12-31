import "dart:typed_data";

import "package:flutter_soloud/flutter_soloud.dart";
import "package:webos_video/webos_video.dart";

/// Where a webOS video's sound goes: fed a little ahead of where it is heard.
abstract class VideoSound {
  /// Adds stereo 16-bit frames at [videoSoundRate].
  void add(Uint8List bytes);

  /// Nothing more will be added.
  void end();

  /// How much of what was added has been heard.
  Duration get played;

  void setPaused(bool paused);

  void setVolume(double volume);

  void setSpeed(double speed);

  void close();
}

/// [VideoSound] on SoLoud, which the app's other sound goes through too.
class SoLoudVideoSound implements VideoSound {
  SoLoudVideoSound._(this._source, this._handle);

  static Future<SoLoudVideoSound> open({
    required double volume,
    required double speed,
    required bool paused,
  }) async {
    final soloud = SoLoud.instance;
    if (!soloud.isInitialized) await soloud.init();
    final source = soloud.setBufferStream(
      bufferingType: BufferingType.released,
      bufferingTimeNeeds: 0.2,
      sampleRate: videoSoundRate,
      channels: Channels.stereo,
    );
    final handle = soloud.play(source, volume: volume, paused: paused);
    soloud.setRelativePlaySpeed(handle, speed);
    return SoLoudVideoSound._(source, handle);
  }

  final AudioSource _source;
  final SoundHandle _handle;

  SoLoud get _soloud => SoLoud.instance;

  @override
  void add(Uint8List bytes) => _soloud.addAudioDataStream(_source, bytes);

  @override
  void end() => _soloud.setDataIsEnded(_source);

  @override
  Duration get played => _soloud.getStreamTimeConsumed(_source);

  @override
  void setPaused(bool paused) => _soloud.setPause(_handle, paused);

  @override
  void setVolume(double volume) => _soloud.setVolume(_handle, volume);

  @override
  void setSpeed(double speed) => _soloud.setRelativePlaySpeed(_handle, speed);

  @override
  void close() => _soloud.disposeSource(_source);
}
