import "dart:typed_data";

import "mp3_encoder.dart" show PcmEncoder;

/// Writes 16-bit stereo 44.1 kHz audio as a WAV file.
///
/// The first bytes of the stream are a header with no length; [header] is the
/// real one, which goes over them when the audio has ended.
class WavEncoder implements PcmEncoder {
  int _bytes = 0;
  bool _started = false;

  static const _headerSize = 44;

  Uint8List get _placeholder => _build(0);

  @override
  Future<Uint8List> encode(Int16List left, Int16List right) async {
    final out = BytesBuilder(copy: false);
    if (!_started) {
      _started = true;
      out.add(_placeholder);
    }
    final pcm = ByteData(left.length * 4);
    for (var i = 0; i < left.length; i++) {
      pcm.setInt16(i * 4, left[i], Endian.little);
      pcm.setInt16(i * 4 + 2, right[i], Endian.little);
    }
    _bytes += left.length * 4;
    out.add(pcm.buffer.asUint8List());
    return out.takeBytes();
  }

  @override
  Future<Uint8List> flush() async {
    if (_started) return Uint8List(0);
    _started = true;
    return _placeholder;
  }

  @override
  Future<Uint8List> header() async => _build(_bytes);

  Uint8List _build(int dataBytes) {
    final data = ByteData(_headerSize);
    void tag(int at, String text) {
      for (var i = 0; i < text.length; i++) {
        data.setUint8(at + i, text.codeUnitAt(i));
      }
    }

    tag(0, "RIFF");
    data.setUint32(4, 36 + dataBytes, Endian.little);
    tag(8, "WAVE");
    tag(12, "fmt ");
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little); // PCM
    data.setUint16(22, 2, Endian.little);
    data.setUint32(24, 44100, Endian.little);
    data.setUint32(28, 44100 * 4, Endian.little);
    data.setUint16(32, 4, Endian.little);
    data.setUint16(34, 16, Endian.little);
    tag(36, "data");
    data.setUint32(40, dataBytes, Endian.little);
    return data.buffer.asUint8List();
  }

  @override
  void close() {}
}

/// Writes 16-bit stereo 44.1 kHz audio as a FLAC file: each channel of a
/// 4096-sample block is predicted from the samples before it with the best of
/// the five fixed predictors, and what is left is Rice coded. Silence is a
/// constant, and a block that would not get smaller is stored as it is.
///
/// The first bytes of the stream are a STREAMINFO block with no length; [header]
/// is the real one, which goes over them when the audio has ended.
class FlacEncoder implements PcmEncoder {
  static const blockSize = 4096;

  final _left = <int>[];
  final _right = <int>[];
  int _frame = 0;
  int _samples = 0;
  int _minFrame = 0;
  int _maxFrame = 0;
  bool _started = false;

  static final _crc8 = _table(8, 0x07);
  static final _crc16 = _table(16, 0x8005);

  @override
  Future<Uint8List> encode(Int16List left, Int16List right) async {
    final out = BytesBuilder(copy: false);
    _begin(out);
    _left.addAll(left);
    _right.addAll(right);
    while (_left.length >= blockSize) {
      _emit(out, blockSize);
    }
    return out.takeBytes();
  }

  @override
  Future<Uint8List> flush() async {
    final out = BytesBuilder(copy: false);
    _begin(out);
    if (_left.isNotEmpty) _emit(out, _left.length);
    return out.takeBytes();
  }

  @override
  Future<Uint8List> header() async => _streamInfo(_samples);

  @override
  void close() {}

  void _begin(BytesBuilder out) {
    if (_started) return;
    _started = true;
    out.add(_streamInfo(0));
  }

  void _emit(BytesBuilder out, int count) {
    final left = _left.sublist(0, count);
    final right = _right.sublist(0, count);
    _left.removeRange(0, count);
    _right.removeRange(0, count);
    final bytes = _frameBytes(left, right);
    out.add(bytes);
    _samples += count;
    _frame++;
    _minFrame = _minFrame == 0 || bytes.length < _minFrame
        ? bytes.length
        : _minFrame;
    if (bytes.length > _maxFrame) _maxFrame = bytes.length;
  }

  /// "fLaC" and a STREAMINFO block, the only one, so also the last.
  Uint8List _streamInfo(int samples) {
    final bits = _Bits()
      ..write(0x80, 8) // last block, type 0
      ..write(34, 24)
      ..write(blockSize, 16)
      ..write(blockSize, 16)
      ..write(_minFrame, 24)
      ..write(_maxFrame, 24)
      ..write(44100, 20)
      ..write(1, 3) // two channels
      ..write(15, 5) // 16 bits
      ..write(samples, 36);
    for (var i = 0; i < 16; i++) {
      bits.write(0, 8); // no MD5: unknown
    }
    return Uint8List.fromList([0x66, 0x4c, 0x61, 0x43, ...bits.bytes()]);
  }

  Uint8List _frameBytes(List<int> left, List<int> right) {
    final count = left.length;
    final bits = _Bits()
      ..write(0xfff8, 16) // sync, fixed block size
      ..write(count == blockSize ? 12 : 7, 4)
      ..write(9, 4) // 44.1 kHz
      ..write(1, 4) // two channels, independent
      ..write(4, 3) // 16 bits
      ..write(0, 1);
    _utf8(bits, _frame);
    if (count != blockSize) bits.write(count - 1, 16);
    bits.write(_crcOf(_crc8, bits.bytes(), 8), 8);
    _subframe(bits, left);
    _subframe(bits, right);
    bits.align();
    bits.write(_crcOf(_crc16, bits.bytes(), 16), 16);
    return bits.bytes();
  }

  void _subframe(_Bits bits, List<int> x) {
    if (x.every((v) => v == x.first)) {
      bits
        ..write(0, 8) // constant
        ..write(x.first & 0xffff, 16);
      return;
    }
    // The order whose residual is the smallest overall, then its best Rice
    // parameter.
    var bestOrder = 0;
    var bestSum = 1 << 62;
    var bestResidual = const <int>[];
    for (var order = 0; order <= 4 && order < x.length; order++) {
      final residual = _residual(x, order);
      var sum = 0;
      for (final r in residual) {
        sum += r < 0 ? -r : r;
      }
      if (sum < bestSum) {
        bestSum = sum;
        bestOrder = order;
        bestResidual = residual;
      }
    }
    final (bestK, size) = _bestRice(bestResidual, bestSum);
    if (bestOrder * 16 + size >= x.length * 16) {
      bestOrder = -1;
    }
    if (bestOrder < 0) {
      bits.write(0x02, 8); // verbatim
      for (final v in x) {
        bits.write(v & 0xffff, 16);
      }
      return;
    }
    bits.write((8 + bestOrder) << 1, 8);
    for (var i = 0; i < bestOrder; i++) {
      bits.write(x[i] & 0xffff, 16);
    }
    bits
      ..write(0, 2) // Rice, 4-bit parameter
      ..write(0, 4) // one partition
      ..write(bestK, 4);
    for (final r in bestResidual) {
      final u = r >= 0 ? r << 1 : ((-r) << 1) - 1;
      bits.unary(u >> bestK);
      if (bestK > 0) bits.write(u & ((1 << bestK) - 1), bestK);
    }
  }

  /// What is left of [x] after the fixed predictor of [order]: the order-th
  /// difference.
  static List<int> _residual(List<int> x, int order) {
    final out = <int>[];
    for (var i = order; i < x.length; i++) {
      out.add(switch (order) {
        0 => x[i],
        1 => x[i] - x[i - 1],
        2 => x[i] - 2 * x[i - 1] + x[i - 2],
        3 => x[i] - 3 * x[i - 1] + 3 * x[i - 2] - x[i - 3],
        _ => x[i] - 4 * x[i - 1] + 6 * x[i - 2] - 4 * x[i - 3] + x[i - 4],
      });
    }
    return out;
  }

  /// The Rice parameter (0 to 14) that codes [residual] in the fewest bits,
  /// found near the one its mean suggests, and the bits that takes with the
  /// subframe's own coding. [absSum] is the sum of the residual's magnitudes.
  static (int, int) _bestRice(List<int> residual, int absSum) {
    final mean = absSum / residual.length;
    var guess = 0;
    while (guess < 14 && (1 << (guess + 1)) <= mean) {
      guess++;
    }
    var bestK = guess;
    var best = 1 << 62;
    for (var k = (guess - 1).clamp(0, 14); k <= (guess + 1).clamp(0, 14); k++) {
      var total = 0;
      for (final r in residual) {
        final u = r >= 0 ? r << 1 : ((-r) << 1) - 1;
        total += (u >> k) + 1 + k;
      }
      if (total < best) {
        best = total;
        bestK = k;
      }
    }
    return (bestK, best + 10 + 8);
  }

  /// A frame number as FLAC's UTF-8 style code.
  static void _utf8(_Bits bits, int n) {
    if (n < 0x80) {
      bits.write(n, 8);
    } else if (n < 0x800) {
      bits
        ..write(0xc0 | (n >> 6), 8)
        ..write(0x80 | (n & 0x3f), 8);
    } else if (n < 0x10000) {
      bits
        ..write(0xe0 | (n >> 12), 8)
        ..write(0x80 | ((n >> 6) & 0x3f), 8)
        ..write(0x80 | (n & 0x3f), 8);
    } else if (n < 0x200000) {
      bits
        ..write(0xf0 | (n >> 18), 8)
        ..write(0x80 | ((n >> 12) & 0x3f), 8)
        ..write(0x80 | ((n >> 6) & 0x3f), 8)
        ..write(0x80 | (n & 0x3f), 8);
    } else {
      bits
        ..write(0xf8 | (n >> 24), 8)
        ..write(0x80 | ((n >> 18) & 0x3f), 8)
        ..write(0x80 | ((n >> 12) & 0x3f), 8)
        ..write(0x80 | ((n >> 6) & 0x3f), 8)
        ..write(0x80 | (n & 0x3f), 8);
    }
  }

  static List<int> _table(int width, int poly) {
    final top = 1 << (width - 1);
    final mask = (1 << width) - 1;
    return [
      for (var i = 0; i < 256; i++)
        () {
          var crc = i << (width - 8);
          for (var bit = 0; bit < 8; bit++) {
            crc = crc & top != 0
                ? ((crc << 1) ^ poly) & mask
                : (crc << 1) & mask;
          }
          return crc;
        }(),
    ];
  }

  static int _crcOf(List<int> table, Uint8List bytes, int width) {
    final mask = (1 << width) - 1;
    var crc = 0;
    for (final b in bytes) {
      crc = (table[((crc >> (width - 8)) ^ b) & 0xff] ^ (crc << 8)) & mask;
    }
    return crc;
  }
}

/// Bits written most significant first.
class _Bits {
  final _out = BytesBuilder(copy: false);
  int _current = 0;
  int _held = 0;

  void write(int value, int count) {
    for (var i = count - 1; i >= 0; i--) {
      _current = (_current << 1) | ((value >> i) & 1);
      if (++_held == 8) {
        _out.addByte(_current);
        _current = 0;
        _held = 0;
      }
    }
  }

  /// [count] zeros and a one.
  void unary(int count) {
    for (var i = 0; i < count; i++) {
      write(0, 1);
    }
    write(1, 1);
  }

  void align() {
    while (_held != 0) {
      write(0, 1);
    }
  }

  /// Every whole byte so far, as a copy.
  Uint8List bytes() {
    final all = _out.toBytes();
    return all;
  }
}
