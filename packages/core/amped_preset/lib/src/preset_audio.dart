import "dart:math";
import "dart:typed_data";

import "package:amped_vis_api/amped_vis_api.dart";

/// One frequency band's level over time.
class PresetBand {
  PresetBand(this.first, this.last);

  /// The first and last of the spectrum's values in the band.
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
    var sum = 0.0;
    for (final channel in frame.spectrum) {
      for (var bin = first; bin <= last; bin++) {
        sum += channel[bin];
      }
    }
    final raw = sum / (frame.spectrum.length * (last - first + 1));
    final before = _average;
    level = max(raw, level * exp(-dt / 0.15));
    _average += (raw - _average) * (1 - exp(-dt / 1.0));
    relative = min(level / max(_average, 0.005), 4);
    return (raw, before);
  }
}

/// The audio a preset reads, worked out from the visualization API's frames.
class PresetAudio {
  VisFrame _frame = VisFrame.silent();

  final PresetBand bass = PresetBand(0, 5);
  final PresetBand mid = PresetBand(6, 79);
  final PresetBand treble = PresetBand(80, VisFrame.spectrumBins - 1);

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
  double spec(double f, int channel) => _read(_frame.spectrum, f, channel);

  /// The waveform (-1..1) at [p], from 0 (oldest) to 1 (newest).
  double wave(double p, int channel) => _read(_frame.waveform, p, channel);

  /// The value of [channel] at [at] (0..1) along its values, between the
  /// two nearest.
  static double _read(List<Float32List> channels, double at, int channel) {
    final end = channels.first.length - 1;
    final place = (at < 0 ? 0.0 : (at > 1 ? 1.0 : at)) * end;
    final i = place.floor(), t = place - i;
    final j = i < end ? i + 1 : i;
    double read(Float32List values) => values[i] + (values[j] - values[i]) * t;

    return channel < 0
        ? (read(channels[0]) + read(channels[1])) / 2
        : read(channels[channel]);
  }
}
