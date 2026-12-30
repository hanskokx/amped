/// Video decoding for Amped on webOS: FFmpeg, read through
/// `src/webos_video.c`. The library exists in the webOS build alone, so nothing
/// here may be called elsewhere.
library;

import "dart:ffi";
import "dart:isolate";
import "dart:typed_data";

import "package:ffi/ffi.dart";

/// The sound a [VideoDecoder] hands out: stereo, 16-bit, at this rate.
const int videoSoundRate = 48000;

/// What a file turned out to hold.
class VideoInfo {
  const VideoInfo({
    required this.length,
    required this.hasSound,
    this.width = 0,
    this.height = 0,
    this.pictureWidth = 0,
    this.pictureHeight = 0,
  });

  /// Zero when the file does not say.
  final Duration length;

  final bool hasSound;

  /// The size the video is meant to be shown at; zero with no picture.
  final int width, height;

  /// The size of the pictures handed out, which fit a smaller box.
  final int pictureWidth, pictureHeight;

  bool get hasPicture => pictureWidth > 0 && pictureHeight > 0;
}

/// A video being decoded ahead of where it is played.
abstract class VideoDecoder {
  VideoInfo get info;

  /// The RGBA picture due at [clock], or `null` when there is no new one. The
  /// bytes are valid until the next call.
  Uint8List? picture(Duration clock);

  /// Up to [frames] frames of sound, as bytes; empty when none is decoded yet
  /// and `null` once all of it has been handed out.
  Uint8List? sound(int frames);

  /// Whether every picture has been decoded and handed out.
  bool get picturesFinished;

  void seek(Duration position);

  void close();
}

final class _Handle extends Opaque {}

@Native<Pointer<_Handle> Function(Pointer<Utf8>, Int32, Int32)>(
  symbol: "wv_open",
)
external Pointer<_Handle> _open(Pointer<Utf8> location, int width, int height);

@Native<Void Function(Pointer<_Handle>, Pointer<Int64>)>(symbol: "wv_info")
external void _info(Pointer<_Handle> handle, Pointer<Int64> out);

@Native<Int64 Function(Pointer<_Handle>, Int64, Pointer<Uint8>)>(
  symbol: "wv_video",
)
external int _video(Pointer<_Handle> handle, int clock, Pointer<Uint8> out);

@Native<Int32 Function(Pointer<_Handle>, Pointer<Int16>, Int32)>(
  symbol: "wv_audio",
)
external int _audio(Pointer<_Handle> handle, Pointer<Int16> out, int max);

@Native<Int32 Function(Pointer<_Handle>)>(symbol: "wv_video_finished")
external int _videoFinished(Pointer<_Handle> handle);

@Native<Void Function(Pointer<_Handle>, Int64)>(symbol: "wv_seek")
external void _seek(Pointer<_Handle> handle, int position);

@Native<Void Function(Pointer<_Handle>)>(symbol: "wv_close")
external void _close(Pointer<_Handle> handle);

/// [VideoDecoder] on FFmpeg.
class FfmpegVideoDecoder implements VideoDecoder {
  FfmpegVideoDecoder._(this._handle, this.info)
    : _picture = calloc<Uint8>(
        info.hasPicture ? info.pictureWidth * info.pictureHeight * 4 : 1,
      );

  static const int _soundFrames = 4800;

  Pointer<_Handle> _handle;
  final Pointer<Uint8> _picture;
  final Pointer<Int16> _sound = calloc<Int16>(_soundFrames * 2);

  @override
  final VideoInfo info;

  /// Opens a file or an `http` address, with pictures that fit in [maxWidth] by
  /// [maxHeight]; `null` when there is nothing in it to play.
  static Future<FfmpegVideoDecoder?> open(
    String location, {
    int maxWidth = 640,
    int maxHeight = 360,
  }) async {
    // Reading the start of a file can take a while.
    final address = await Isolate.run(
      () => using(
        (arena) => _open(
          location.toNativeUtf8(allocator: arena),
          maxWidth,
          maxHeight,
        ).address,
      ),
    );
    if (address == 0) return null;
    final handle = Pointer<_Handle>.fromAddress(address);
    final info = using((arena) {
      final values = arena<Int64>(6);
      _info(handle, values);
      return VideoInfo(
        length: Duration(milliseconds: values[0]),
        width: values[1],
        height: values[2],
        pictureWidth: values[3],
        pictureHeight: values[4],
        hasSound: values[5] != 0,
      );
    });
    return FfmpegVideoDecoder._(handle, info);
  }

  bool get _closed => _handle == nullptr;

  @override
  Uint8List? picture(Duration clock) {
    if (_closed || !info.hasPicture) return null;
    if (_video(_handle, clock.inMilliseconds, _picture) < 0) return null;
    return _picture.asTypedList(info.pictureWidth * info.pictureHeight * 4);
  }

  @override
  Uint8List? sound(int frames) {
    if (_closed) return null;
    final got = _audio(
      _handle,
      _sound,
      frames < _soundFrames ? frames : _soundFrames,
    );
    if (got < 0) return null;
    return _sound.cast<Uint8>().asTypedList(got * 4);
  }

  @override
  bool get picturesFinished => _closed || _videoFinished(_handle) != 0;

  @override
  void seek(Duration position) {
    if (!_closed) _seek(_handle, position.inMilliseconds);
  }

  @override
  void close() {
    if (_closed) return;
    _close(_handle);
    _handle = nullptr;
    calloc.free(_picture);
    calloc.free(_sound);
  }
}
