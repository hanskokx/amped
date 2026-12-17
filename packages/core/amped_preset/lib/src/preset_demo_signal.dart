/// The sound a studio previews a preset with when it has no other: a short
/// loop made here, from sines and noise, so that no recording comes with it.
library;

import "dart:math";
import "dart:typed_data";

/// A sound"s two channels.
class StereoSound {
  StereoSound(this.left, this.right, this.sampleRate);

  final Float32List left;
  final Float32List right;
  final int sampleRate;

  double get seconds => left.length / sampleRate;
}

const int _rate = 44100;

/// A beat"s length at 120 beats a minute.
const double _beat = 0.5;

const int _bars = 8;

/// The root of each bar"s chord, in semitones from A, and whether it is
/// minor: A minor, F, C and G.
const List<(int, bool)> _chords = [
  (0, true),
  (-4, false),
  (3, false),
  (-2, false),
];

double _pitch(num semitones) => 220 * pow(2, semitones / 12).toDouble();

/// Eight bars of drums, bass, chords and a high line that crosses from side
/// to side. It is the same every time, and loops without a seam. Its parts
/// come and go, so that a preset can be seen with quiet and with busy sound.
StereoSound demoSignal() {
  const length = _rate * _bars * 4 ~/ 2;
  final left = Float32List(length), right = Float32List(length);
  final random = Random(7);

  /// Adds what [wave] gives for each of [seconds] from [start], placed from
  /// left (-1) to right (1) by [pan].
  void play(
    double start,
    double seconds,
    double Function(double t) wave, {
    double pan = 0,
  }) {
    final first = (start * _rate).round();
    final count = (seconds * _rate).round();
    final toLeft = min(1.0, 1 - pan), toRight = min(1.0, 1 + pan);
    for (var i = 0; i < count; i++) {
      final value = wave(i / _rate);
      // A tail past the end comes back round at the start.
      final at = (first + i) % length;
      left[at] += value * toLeft;
      right[at] += value * toRight;
    }
  }

  for (var bar = 0; bar < _bars; bar++) {
    final (root, minor) = _chords[bar % _chords.length];
    final third = minor ? 3 : 4;
    final start = bar * 4 * _beat;
    final drums = bar != 3;

    // The chord, soft and slow.
    for (final (i, note) in [0, third, 7].indexed) {
      final frequency = _pitch(root + note);
      play(start, 4 * _beat, (t) {
        final swell = min(1.0, min(t / 0.3, (4 * _beat - t) / 0.2));
        return (sin(2 * pi * frequency * t) +
                0.3 * sin(4 * pi * frequency * t)) *
            0.035 *
            swell;
      }, pan: (i - 1) * 0.5);
    }

    for (var beat = 0; beat < 4; beat++) {
      final at = start + beat * _beat;
      if (drums) {
        // The kick: a sine that falls.
        play(at, 0.3, (t) {
          final phase = 2 * pi * (48 * t + 90 * 0.03 * (1 - exp(-t / 0.03)));
          return sin(phase) * 0.5 * exp(-t / 0.11);
        });
        // The snare, on the second and fourth beats.
        if (beat.isOdd) {
          play(at, 0.2, (t) {
            return ((random.nextDouble() * 2 - 1) * 0.2 +
                    sin(2 * pi * 185 * t) * 0.12) *
                exp(-t / 0.05);
          });
        }
      }
      // Hi-hats on the eighths, from the sides in turn.
      for (var eighth = 0; eighth < 2; eighth++) {
        var before = 0.0;
        play(at + eighth * _beat / 2, 0.07, (t) {
          final noise = random.nextDouble() * 2 - 1;
          final high = noise - before;
          before = noise;
          return high * (eighth == 1 ? 0.09 : 0.05) * exp(-t / 0.015);
        }, pan: eighth == 1 ? 0.55 : -0.55);
      }
      // The bass, on the off beats.
      if (bar >= 1) {
        final frequency = _pitch(root - 24);
        play(at + _beat / 2, _beat / 2, (t) {
          var value = 0.0;
          for (var harmonic = 1; harmonic <= 6; harmonic++) {
            value +=
                sin(2 * pi * frequency * harmonic * t) / (harmonic * harmonic);
          }
          return value *
              0.2 *
              min(1, t / 0.005) *
              min(1, (_beat / 2 - t) / 0.02);
        });
      }
    }

    // The high line, in sixteenths, for half of the loop.
    if (bar >= 4 || bar == 2) {
      for (var step = 0; step < 16; step++) {
        final note = [0, third, 7, 12, 7, third][step % 6] + root + 24;
        final frequency = _pitch(note);
        play(start + step * _beat / 4, _beat / 4, (t) {
          return (sin(2 * pi * frequency * t) +
                  0.25 * sin(6 * pi * frequency * t)) *
              0.09 *
              min(1, t / 0.003) *
              exp(-t / 0.07);
        }, pan: sin(2 * pi * (bar * 16 + step) / 32) * 0.8);
      }
    }
  }

  // Hold the peaks inside full scale without hard clipping.
  for (final channel in [left, right]) {
    for (var i = 0; i < channel.length; i++) {
      final value = channel[i];
      channel[i] = value / (1 + value.abs() * 0.25);
    }
  }
  return StereoSound(left, right, _rate);
}
