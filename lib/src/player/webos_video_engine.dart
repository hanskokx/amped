import "dart:async";
import "dart:ui" as ui;

import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";
import "package:webos_video/webos_video.dart";

import "video_engine.dart";
import "webos_video_sound.dart";

/// Opens a video for [WebOSVideoEngine] to play; `null` when it can't be.
typedef OpenVideo = Future<VideoDecoder?> Function(String location);

/// Makes where a video's sound goes.
typedef OpenVideoSound = Future<VideoSound> Function({
  required double volume,
  required double speed,
  required bool paused,
});

/// Turns a picture's RGBA bytes into an image.
typedef ReadPicture = Future<ui.Image> Function(
  Uint8List bytes,
  int width,
  int height,
);

/// [VideoEngine] for webOS, which has no player library: FFmpeg decodes, the
/// app draws each picture, and the sound goes through SoLoud. The sound is the
/// clock the pictures follow.
///
/// It has no subtitles, chapters or choice of tracks, and no way to take the
/// sound out of a file.
class WebOSVideoEngine extends VideoEngine {
  WebOSVideoEngine({
    OpenVideo? open,
    OpenVideoSound? openSound,
    ReadPicture? readPicture,
    Duration? tick = const Duration(milliseconds: 15),
  }) : _open = open ?? FfmpegVideoDecoder.open,
       _openSound = openSound ?? SoLoudVideoSound.open,
       _readPicture = readPicture ?? _decodeRgba,
       _tickEvery = tick;

  final OpenVideo _open;
  final OpenVideoSound _openSound;
  final ReadPicture _readPicture;

  /// `null` leaves the ticking to the caller.
  final Duration? _tickEvery;

  /// How far ahead of what is heard the sound is fed.
  static const Duration _ahead = Duration(seconds: 1);
  static const int _chunk = 4800;

  VideoDecoder? _decoder;
  VideoSound? _sound;
  Timer? _timer;
  int _request = 0;
  int _seeks = 0;
  VoidCallback? _onFinished;

  bool _paused = false;
  double _volume = 1;
  double _speed = 1;

  /// Where the position is counted from.
  Duration _base = Duration.zero;

  /// Counts the position when there is no sound to.
  final Stopwatch _watch = Stopwatch();

  /// How much sound has been fed, and whether that was all of it.
  int _fed = 0;
  bool _allFed = false;

  bool _reading = false;

  /// While the sound is being made again after a seek.
  bool _reopening = false;

  @override
  bool get active => _decoder != null;

  @override
  ui.Size? get videoSize {
    final info = _decoder?.info;
    if (info == null || !info.hasPicture) return null;
    return ui.Size(info.width.toDouble(), info.height.toDouble());
  }

  @override
  final ValueNotifier<int?> textureId = ValueNotifier(null);

  @override
  final ValueNotifier<ui.Image?> picture = ValueNotifier(null);

  @override
  Future<String?> extractAudio(String location) async => null;

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
  }) async {
    _end();
    final request = ++_request;
    _volume = volume;
    _speed = speed;
    _paused = false;
    VideoDecoder? decoder;
    VideoSound? sound;
    try {
      decoder = await _open(_address(location));
      if (request != _request) {
        decoder?.close();
        return null;
      }
      if (decoder != null && decoder.info.hasSound) {
        sound = await _openSound(
          volume: _volume,
          speed: _speed,
          paused: _paused,
        );
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not play the video",
        level: Level.warning,
        module: "VideoEngine",
        metadata: {"location": location, "error": "$error"},
      );
      decoder?.close();
      decoder = null;
    }
    if (request != _request) {
      decoder?.close();
      sound?.close();
      return null;
    }
    if (decoder == null) {
      notifyListeners();
      return null;
    }
    _decoder = decoder;
    _sound = sound;
    _onFinished = onFinished;
    _countFrom(Duration.zero);
    final every = _tickEvery;
    if (every != null) _timer = Timer.periodic(every, (_) => tick());
    tick();
    notifyListeners();
    return decoder.info.length;
  }

  /// FFmpeg reads a path with a colon in it as naming a protocol.
  static String _address(String location) =>
      location.startsWith("http://") || location.startsWith("file:")
      ? location
      : "file:$location";

  @override
  Duration get position {
    if (_decoder == null) return Duration.zero;
    final sound = _sound;
    if (sound != null) return _base + sound.played;
    return _base + _watch.elapsed * _speed;
  }

  void _countFrom(Duration position) {
    _base = position;
    _fed = 0;
    _allFed = false;
    _watch
      ..stop()
      ..reset();
    if (!_paused) _watch.start();
  }

  Duration get _fedTime =>
      Duration(microseconds: _fed * 1000000 ~/ videoSoundRate);

  /// Feeds the sound, shows the picture that is due, and notices the end.
  @visibleForTesting
  void tick() {
    final decoder = _decoder;
    if (decoder == null) return;
    _feed(decoder);
    _show(decoder);
    if (_paused || _reopening) return;
    // The sound over, the clock carries any pictures left.
    final sound = _sound;
    if (sound != null &&
        _allFed &&
        sound.played >= _fedTime - const Duration(milliseconds: 100)) {
      final at = position;
      sound.close();
      _sound = null;
      _countFrom(at);
    }
    if (_sound != null) return;
    final info = decoder.info;
    if (info.hasPicture && !decoder.picturesFinished) return;
    final finished = _onFinished;
    _onFinished = null;
    finished?.call();
  }

  void _feed(VideoDecoder decoder) {
    final sound = _sound;
    if (sound == null || _allFed) return;
    while (_fedTime - sound.played < _ahead) {
      final bytes = decoder.sound(_chunk);
      if (bytes == null) {
        _allFed = true;
        sound.end();
        return;
      }
      if (bytes.isEmpty) return;
      // Four bytes to a stereo 16-bit frame.
      _fed += bytes.length ~/ 4;
      sound.add(bytes);
    }
  }

  void _show(VideoDecoder decoder) {
    // One at a time: a slow device skips pictures instead of queueing them.
    if (_reading) return;
    final bytes = decoder.picture(position);
    if (bytes == null) return;
    _reading = true;
    final request = _request;
    final info = decoder.info;
    unawaited(
      _readPicture(bytes, info.pictureWidth, info.pictureHeight).then(
        (image) {
          _reading = false;
          if (request != _request) {
            image.dispose();
            return;
          }
          final last = picture.value;
          picture.value = image;
          last?.dispose();
        },
        onError: (Object error) {
          _reading = false;
        },
      ),
    );
  }

  static Future<ui.Image> _decodeRgba(Uint8List bytes, int width, int height) {
    final read = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      bytes,
      width,
      height,
      ui.PixelFormat.rgba8888,
      read.complete,
    );
    return read.future;
  }

  @override
  void setPaused(bool paused) {
    if (_decoder == null) return;
    _paused = paused;
    paused ? _watch.stop() : _watch.start();
    _sound?.setPaused(paused);
  }

  @override
  void seek(Duration position) {
    final decoder = _decoder;
    if (decoder == null) return;
    decoder.seek(position);
    // What was fed is from before; a stream can't be rewound, so it is new.
    final hadSound = decoder.info.hasSound;
    _sound?.close();
    _sound = null;
    _countFrom(position);
    if (hadSound) unawaited(_reopenSound(position));
  }

  Future<void> _reopenSound(Duration position) async {
    final request = _request;
    final seek = ++_seeks;
    _reopening = true;
    _watch.stop();
    VideoSound? sound;
    try {
      sound = await _openSound(
        volume: _volume,
        speed: _speed,
        paused: _paused,
      );
    } on Object catch (error) {
      Arcane.log(
        "Could not start a video's sound again",
        level: Level.warning,
        module: "VideoEngine",
        metadata: {"error": "$error"},
      );
    }
    // Stopped, or another seek got here first.
    if (request != _request || seek != _seeks) {
      sound?.close();
      return;
    }
    _reopening = false;
    _sound = sound;
    // It may have changed while the sound was being made.
    sound?.setPaused(_paused);
    if (sound == null && !_paused) _watch.start();
  }

  @override
  void setVolume(double volume) {
    _volume = volume;
    _sound?.setVolume(volume);
  }

  @override
  void setSpeed(double speed) {
    if (_sound == null) {
      // What has passed was at the old speed.
      final at = position;
      _base = at;
      _watch.reset();
    }
    _speed = speed;
    _sound?.setSpeed(speed);
  }

  void _end() {
    _timer?.cancel();
    _timer = null;
    _onFinished = null;
    _reopening = false;
    _sound?.close();
    _sound = null;
    _decoder?.close();
    _decoder = null;
    final last = picture.value;
    picture.value = null;
    last?.dispose();
  }

  @override
  Future<void> stop() async {
    _request++;
    final was = active;
    _end();
    if (was) notifyListeners();
  }

  @override
  void dispose() {
    _end();
    textureId.dispose();
    picture.dispose();
    super.dispose();
  }
}
