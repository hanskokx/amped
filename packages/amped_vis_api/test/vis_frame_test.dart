import "dart:math";
import "dart:typed_data";

import "package:amped_vis_api/amped_vis_api.dart";
import "package:test/test.dart";

/// [length] samples of a sine that goes through [cycles] in every
/// [VisFrame.windowSize] samples, so that it falls on bin [cycles].
Float32List _sine(
  double cycles, {
  double amplitude = 0.2,
  int length = VisFrame.windowSize,
}) => Float32List.fromList([
  for (var i = 0; i < length; i++)
    amplitude * sin(2 * pi * cycles * i / VisFrame.windowSize),
]);

int _loudest(Float32List values) {
  var loudest = 0;
  for (var i = 1; i < values.length; i++) {
    if (values[i] > values[loudest]) loudest = i;
  }
  return loudest;
}

void main() {
  test("a sine reads its amplitude times the gain in its own value", () {
    final frame = VisFrame.analyze(_sine(23), _sine(200, amplitude: 0.1));
    final [left, right] = frame.spectrum;
    expect(left.length, VisFrame.spectrumBins);
    // Value 0 is the first step above 0 Hz.
    expect(_loudest(left), 22);
    expect(left[22], closeTo(0.2 * VisFrame.spectrumGain, 1e-4));
    // The Hann window spreads it into the two neighbors, at half.
    expect(left[21], closeTo(left[22] / 2, 1e-4));
    expect(left[23], closeTo(left[22] / 2, 1e-4));
    expect(left[30], lessThan(1e-4));
    // The channels stay apart, though one transform works out both.
    expect(_loudest(right), 199);
    expect(right[199], closeTo(0.1 * VisFrame.spectrumGain, 1e-4));
    expect(right[22], lessThan(1e-4));
    expect(left[199], lessThan(1e-4));
  });

  test("matches the Fourier transform written out", () {
    final random = Random(3);
    Float32List noise() => Float32List.fromList([
      for (var i = 0; i < VisFrame.windowSize; i++)
        (random.nextDouble() - 0.5) / 8,
    ]);
    final signals = [noise(), noise()];
    final frame = VisFrame.analyze(signals[0], signals[1]);
    const n = VisFrame.windowSize;
    for (var channel = 0; channel < 2; channel++) {
      for (final k in [1, 2, 17, 255, 256, 511, 512]) {
        var re = 0.0, im = 0.0;
        for (var i = 0; i < n; i++) {
          final value = signals[channel][i] * (0.5 - 0.5 * cos(2 * pi * i / n));
          re += value * cos(2 * pi * k * i / n);
          im -= value * sin(2 * pi * k * i / n);
        }
        final amplitude = sqrt(re * re + im * im) * (k == n / 2 ? 2 : 4) / n;
        expect(
          frame.spectrum[channel][k - 1],
          closeTo(amplitude * VisFrame.spectrumGain, 1e-6),
          reason: "channel $channel, bin $k",
        );
      }
    }
  });

  test("a steady level off center barely shows", () {
    final level = Float32List(VisFrame.windowSize)
      ..fillRange(0, VisFrame.windowSize, 0.1);
    final spectrum = VisFrame.analyze(level, level).spectrum[0];
    // 0 Hz has no value. The window carries half of it into the first one.
    expect(spectrum[0], closeTo(0.1 * VisFrame.spectrumGain, 1e-4));
    expect(spectrum.skip(1), everyElement(lessThan(1e-4)));
  });

  test("a loud sine is held to 1", () {
    final loud = _sine(40, amplitude: 1);
    expect(VisFrame.analyze(loud, loud).spectrum[0][39], 1);
  });

  test("the waveform and spectrum are of the newest samples", () {
    final long = Float32List(3000)..fillRange(0, 3000, 0.5);
    long.fillRange(3000 - VisFrame.windowSize, 3000, 0);
    long[2999] = -0.75;
    final frame = VisFrame.analyze(long, long);
    expect(frame.waveform[0].length, VisFrame.waveSamples);
    expect(frame.waveform[0].last, -0.75);
    expect(frame.waveform[0].first, 0);
    expect(frame.spectrum[0].reduce(max), lessThan(0.01));
  });

  test("with too few samples, silence comes first", () {
    final frame = VisFrame.analyze(
      Float32List.fromList([0.5, 0.25]),
      Float32List(0),
    );
    final wave = frame.waveform[0];
    expect(wave.sublist(wave.length - 3), [0, 0.5, 0.25]);
    expect(frame.waveform[1], everyElement(0));
    // Rounding in the shared transform leaves next to nothing.
    expect(frame.spectrum[1], everyElement(lessThan(1e-9)));
  });

  test("samples out of range or not numbers are held", () {
    final odd = Float32List(VisFrame.windowSize);
    odd[odd.length - 3] = 4;
    odd[odd.length - 2] = double.negativeInfinity;
    odd[odd.length - 1] = double.nan;
    final frame = VisFrame.analyze(odd, odd);
    final wave = frame.waveform[0];
    expect(wave.sublist(wave.length - 3), [1, -1, 0]);
    expect(frame.spectrum[0].every((v) => v >= 0 && v <= 1), isTrue);
  });

  test("a silent frame is all zeros", () {
    final frame = VisFrame.silent();
    for (final values in [...frame.spectrum, ...frame.waveform]) {
      expect(values, everyElement(0));
    }
  });

  test("an earlier frame keeps its values", () {
    final first = VisFrame.analyze(_sine(10), _sine(10));
    VisFrame.analyze(_sine(90), _sine(90));
    expect(_loudest(first.spectrum[0]), 9);
  });
}
