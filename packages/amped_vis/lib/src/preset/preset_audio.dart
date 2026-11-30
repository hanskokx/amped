import "dart:math";

import "package:amped_vis_api/amped_vis_api.dart";

/// One frequency band's level over time.
class PresetBand {
  PresetBand(this.first, this.last);

  /// The first and last of the frame's 256 frequency bins in the band.
  final int first;
  final int last;

  /// 0..1: rises at once, falls smoothly.
  double level = 0;

  /// [level] against the recent average, 0..4.
  double relative = 0;

  double _average = 0;

  void reset() {
    level = 0;
    relative = 0;
    _average = 0;
  }

  /// Takes in [frame], [dt] seconds after the last, and returns its raw
  /// level and the average before it.
  (double, double) update(VisFrame frame, double dt) {
    var sum = 0;
    for (final channel in frame.spectrum) {
      for (var bin = first; bin <= last; bin++) {
        sum += channel[2 * bin + 1];
      }
    }
    final raw = sum / (2 * (last - first + 1) * 255);
    final before = _average;
    level = max(raw, level * exp(-dt / 0.15));
    _average += (raw - _average) * (1 - exp(-dt / 1.0));
    relative = min(level / max(_average, 0.01), 4);
    return (raw, before);
  }
}

/// The audio a preset reads, worked out from the plug-in API's frames.
class PresetAudio {
  VisFrame _frame = VisFrame.silent();

  final PresetBand bass = PresetBand(1, 3);
  final PresetBand mid = PresetBand(4, 40);
  final PresetBand treble = PresetBand(41, 255);

  /// Whether a bass beat starts on this frame.
  bool beat = false;

  /// Seconds since the last beat.
  double _sinceBeat = 1;

  void reset() {
    _frame = VisFrame.silent();
    bass.reset();
    mid.reset();
    treble.reset();
    beat = false;
    _sinceBeat = 1;
  }

  void update(VisFrame frame, double dt) {
    _frame = frame;
    final (raw, average) = bass.update(frame, dt);
    mid.update(frame, dt);
    treble.update(frame, dt);
    _sinceBeat += dt;
    beat = raw > 0.05 && raw > average * 1.4 && _sinceBeat >= 0.2;
    if (beat) _sinceBeat = 0;
  }

  /// The spectrum (0..1) at [f], from 0 (low) to 1 (high), of [channel]
  /// (0 left, 1 right, else the mean of both).
  double spec(double f, int channel) {
    // Past these 512 values the frame only holds a synthetic tail.
    final at = (f < 0 ? 0.0 : (f > 1 ? 1.0 : f)) * 511;
    final i = at.floor(), t = at - i;
    final j = i < 511 ? i + 1 : i;
    double read(int c) {
      final values = _frame.spectrum[c];
      return (values[i] + (values[j] - values[i]) * t) / 255;
    }

    return channel < 0 ? (read(0) + read(1)) / 2 : read(channel);
  }

  /// The waveform (-1..1) at [p], from 0 (oldest) to 1 (newest).
  double wave(double p, int channel) {
    final at = (p < 0 ? 0.0 : (p > 1 ? 1.0 : p)) * 575;
    final i = at.floor(), t = at - i;
    final j = i < 575 ? i + 1 : i;
    double read(int c) {
      final values = _frame.waveform[c];
      final a = values[i].toSigned(8), b = values[j].toSigned(8);
      return (a + (b - a) * t) / 128;
    }

    return channel < 0 ? (read(0) + read(1)) / 2 : read(channel);
  }
}
