/// Encodes 16-bit stereo PCM to MP3 with LAME.
library;

import "dart:ffi";
import "dart:typed_data";

import "package:ffi/ffi.dart";

@Native<Pointer<Void> Function(Int32, Int32, Int32, Int32)>(
  symbol: "amped_lame_open",
)
external Pointer<Void> _open(
  int sampleRate,
  int channels,
  int vbr,
  int value,
);

@Native<
  Int32 Function(
    Pointer<Void>,
    Pointer<Int16>,
    Pointer<Int16>,
    Int32,
    Pointer<Uint8>,
    Int32,
  )
>(symbol: "amped_lame_encode")
external int _encode(
  Pointer<Void> handle,
  Pointer<Int16> left,
  Pointer<Int16> right,
  int samples,
  Pointer<Uint8> out,
  int outSize,
);

@Native<Int32 Function(Pointer<Void>, Pointer<Uint8>, Int32)>(
  symbol: "amped_lame_flush",
)
external int _flush(Pointer<Void> handle, Pointer<Uint8> out, int outSize);

@Native<IntPtr Function(Pointer<Void>, Pointer<Uint8>, IntPtr)>(
  symbol: "amped_lame_tag",
)
external int _tag(Pointer<Void> handle, Pointer<Uint8> out, int outSize);

@Native<Void Function(Pointer<Void>)>(symbol: "amped_lame_close")
external void _close(Pointer<Void> handle);

/// Something went wrong in the encoder: [code] is LAME's own.
class LameException implements Exception {
  const LameException(this.message, [this.code]);

  final String message;
  final int? code;

  @override
  String toString() =>
      "LameException: $message${code == null ? "" : " ($code)"}";
}

/// An MP3 encoder for one stream of audio. The calls block until LAME is done
/// with the audio they carry, so a caller that must not stall (an app's UI)
/// makes them from an isolate: [address] is what to hand it.
class LameEncoder {
  LameEncoder._(this._handle);

  /// Opens an encoder. With [vbr] false it makes a constant [bitrate] in kbps;
  /// with [vbr] true, a variable bitrate at [quality] (0 the best and the
  /// largest, 9 the smallest). Throws a [LameException] when LAME refuses.
  factory LameEncoder.open({
    int sampleRate = 44100,
    int channels = 2,
    bool vbr = false,
    int bitrate = 192,
    int quality = 2,
  }) {
    final handle = _open(
      sampleRate,
      channels,
      vbr ? 1 : 0,
      vbr ? quality : bitrate,
    );
    if (handle == nullptr) {
      throw const LameException("LAME could not start with these settings");
    }
    return LameEncoder._(handle);
  }

  /// The encoder of [address], as an isolate other than the one that opened
  /// it gets it.
  factory LameEncoder.fromAddress(int address) =>
      LameEncoder._(Pointer<Void>.fromAddress(address));

  final Pointer<Void> _handle;

  /// Where the encoder is, to hand to an isolate.
  int get address => _handle.address;

  /// Encodes [left] and [right] (the same length), and returns the MP3 frames
  /// that are ready.
  Uint8List encode(Int16List left, Int16List right) {
    assert(left.length == right.length, "the channels differ in length");
    final samples = left.length;
    final outSize = samples + samples ~/ 4 + 7200;
    return using((arena) {
      final l = arena<Int16>(samples)..asTypedList(samples).setAll(0, left);
      final r = arena<Int16>(samples)..asTypedList(samples).setAll(0, right);
      final out = arena<Uint8>(outSize);
      final written = _encode(_handle, l, r, samples, out, outSize);
      if (written < 0) throw LameException("Encoding failed", written);
      return Uint8List.fromList(out.asTypedList(written));
    });
  }

  /// The frames still held when the audio ends.
  Uint8List flush() => using((arena) {
    final out = arena<Uint8>(7200);
    final written = _flush(_handle, out, 7200);
    if (written < 0) throw LameException("Flushing failed", written);
    return Uint8List.fromList(out.asTypedList(written));
  });

  /// The frame that goes over the first frame of the file once everything
  /// is encoded (after [flush]); it tells players the file's length.
  Uint8List tag() => using((arena) {
    const size = 4096;
    final out = arena<Uint8>(size);
    final written = _tag(_handle, out, size);
    if (written == 0 || written > size) return Uint8List(0);
    return Uint8List.fromList(out.asTypedList(written));
  });

  void close() => _close(_handle);
}
