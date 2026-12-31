import "dart:math";
import "dart:typed_data";

/// The audio a visualization draws from in one frame: the spectrum and the
/// waveform of the left and right channels.
class VisFrame {
  VisFrame._(this.spectrum, this.waveform);

  /// A frame with nothing playing.
  factory VisFrame.silent() => VisFrame._(
    [Float32List(spectrumBins), Float32List(spectrumBins)],
    [Float32List(waveSamples), Float32List(waveSamples)],
  );

  /// Analyzes the latest samples (-1..1) of the [left] and [right] channels.
  /// The spectrum comes from the last [windowSize] of them, with a Hann
  /// window, and the waveform is the last [waveSamples]. Where there are
  /// fewer, silence comes first.
  factory VisFrame.analyze(Float32List left, Float32List right) {
    final (a, b) = _analyzer.run(left, right);
    return VisFrame._([a, b], [_newest(left), _newest(right)]);
  }

  /// The samples the spectrum is worked out from.
  static const int windowSize = 1024;

  /// The values of a channel's spectrum. Value `i` is at `i + 1` times the
  /// sample rate over [windowSize], so they go in even steps up to half the
  /// sample rate. There is none for 0 Hz, where there is nothing to see.
  static const int spectrumBins = windowSize ~/ 2;

  /// The samples of a channel's waveform.
  static const int waveSamples = 576;

  /// What the spectrum multiplies a sine's amplitude by: a steady sine at
  /// 1 / [spectrumGain] of full scale, in the middle of a bin, reads 1.
  static const double spectrumGain = 4;

  /// For the left and the right channel, [spectrumBins] values from 0 to 1,
  /// from low to high frequency. They grow in proportion to amplitude.
  final List<Float32List> spectrum;

  /// For the left and the right channel, [waveSamples] samples from -1 to 1,
  /// the oldest first.
  final List<Float32List> waveform;

  static final _Analyzer _analyzer = _Analyzer(windowSize);

  /// [sample] held to -1..1, with silence for what isn't a number.
  static double _finite(double sample) =>
      sample.isNaN ? 0 : sample.clamp(-1.0, 1.0);

  /// The last [waveSamples] of [samples], silence first where there are fewer.
  static Float32List _newest(Float32List samples) {
    final out = Float32List(waveSamples);
    final offset = samples.length - waveSamples;
    for (var i = max(0, -offset); i < waveSamples; i++) {
      out[i] = _finite(samples[offset + i]);
    }
    return out;
  }
}

/// The magnitude spectra of two real signals of [size] samples, from one
/// complex Fourier transform: one signal goes in as the real part and the
/// other as the imaginary part, and the symmetry of real signals' transforms
/// takes them apart again.
class _Analyzer {
  _Analyzer(this.size)
    : _window = Float64List.fromList([
        // The periodic Hann window.
        for (var i = 0; i < size; i++) 0.5 - 0.5 * cos(2 * pi * i / size),
      ]),
      _cos = Float64List.fromList([
        for (var i = 0; i < size ~/ 2; i++) cos(-2 * pi * i / size),
      ]),
      _sin = Float64List.fromList([
        for (var i = 0; i < size ~/ 2; i++) sin(-2 * pi * i / size),
      ]),
      _order = _bitReversed(size),
      _re = Float64List(size),
      _im = Float64List(size);

  /// A power of two.
  final int size;

  final Float64List _window;

  /// The twiddle factors.
  final Float64List _cos, _sin;

  /// Where each sample goes before the butterflies.
  final Uint16List _order;

  final Float64List _re, _im;

  static Uint16List _bitReversed(int size) {
    final bits = size.bitLength - 1;
    final order = Uint16List(size);
    for (var i = 1; i < size; i++) {
      order[i] = (order[i >> 1] >> 1) | ((i & 1) << (bits - 1));
    }
    return order;
  }

  (Float32List, Float32List) run(Float32List first, Float32List second) {
    final firstOffset = first.length - size;
    final secondOffset = second.length - size;
    for (var i = 0; i < size; i++) {
      final a = firstOffset + i, b = secondOffset + i;
      final at = _order[i];
      _re[at] = a < 0 ? 0 : VisFrame._finite(first[a]) * _window[i];
      _im[at] = b < 0 ? 0 : VisFrame._finite(second[b]) * _window[i];
    }
    _transform();

    final bins = size ~/ 2;
    final one = Float32List(bins), two = Float32List(bins);
    // A sine of amplitude 1 gives a peak of a quarter of the size with this
    // window.
    final scale = VisFrame.spectrumGain * 4 / size;
    for (var k = 1; k <= bins; k++) {
      final mirror = size - k;
      final reSum = _re[k] + _re[mirror], reDiff = _re[k] - _re[mirror];
      final imSum = _im[k] + _im[mirror], imDiff = _im[k] - _im[mirror];
      // Half the sample rate is its own mirror, so it doesn't share its
      // level with a partner.
      final half = k == bins ? scale / 4 : scale / 2;
      one[k - 1] = min(1, sqrt(reSum * reSum + imDiff * imDiff) * half);
      two[k - 1] = min(1, sqrt(imSum * imSum + reDiff * reDiff) * half);
    }
    return (one, two);
  }

  /// The iterative radix-2 transform, in place.
  void _transform() {
    for (var span = 1; span < size; span *= 2) {
      final stride = size ~/ (2 * span);
      for (var offset = 0; offset < span; offset++) {
        final wr = _cos[offset * stride], wi = _sin[offset * stride];
        for (var top = offset; top < size; top += 2 * span) {
          final bottom = top + span;
          final tr = wr * _re[bottom] - wi * _im[bottom];
          final ti = wr * _im[bottom] + wi * _re[bottom];
          _re[bottom] = _re[top] - tr;
          _im[bottom] = _im[top] - ti;
          _re[top] += tr;
          _im[top] += ti;
        }
      }
    }
  }
}
