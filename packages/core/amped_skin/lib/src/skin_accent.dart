/// The accent color of a skin's artwork, for what wears a skin's colors
/// without being drawn from its bitmaps.
library;

import "dart:math" as math;
import "dart:typed_data";
import "dart:ui" as ui;

import "package:color_palette_extractor/color_palette_extractor.dart";
import "package:flutter/painting.dart" show HSLColor;
import "package:image/image.dart" as img;
import "package:oklch_dart/oklch_dart.dart";

/// How vivid [color] is: its chroma, discounted for colors near black or
/// white.
double skinColorVividness(ui.Color color) =>
    _vividness(color.r, color.g, color.b);

double _vividness(double r, double g, double b) {
  final high = math.max(r, math.max(g, b));
  final low = math.min(r, math.min(g, b));
  return (high - low) * (1 - (high + low - 1).abs());
}

/// Below this, a pixel counts as a gray.
const double _minVividness = 0.05;

/// Whether [color] has a hue to speak of: it is not a black, a white or a
/// gray.
bool skinColorHasHue(ui.Color color) {
  final hsl = HSLColor.fromColor(color);
  return hsl.saturation >= 0.15 &&
      hsl.lightness >= 0.08 &&
      hsl.lightness <= 0.95;
}

/// Of every [every]th of the pixels of [rgba], the opaque ones that have a
/// color, as RGBA pixels with full alpha: what [skinAccentOf] takes. (The
/// extractor skips any other alpha, and its groups are wide enough that grays
/// would wash out a muted color.)
Uint8List skinAccentSamples(Uint8List rgba, {int every = 1}) {
  final step = 4 * every;
  final samples = Uint8List((rgba.length ~/ step + 1) * 4);
  var length = 0;
  for (var i = 0; i + 3 < rgba.length; i += step) {
    if (rgba[i + 3] < 200) continue;
    if (_vividness(rgba[i] / 255, rgba[i + 1] / 255, rgba[i + 2] / 255) <
        _minVividness) {
      continue;
    }
    samples
      ..setRange(length, length + 3, rgba, i)
      ..[length + 3] = 255;
    length += 4;
  }
  return Uint8List.sublistView(samples, 0, length);
}

/// How far apart in OKLCH hue, in degrees, two colors of one accent can be.
const double _hueReach = 7.5;

/// The accent of [samples] ([skinAccentSamples]): of the colors they group
/// into, the average of those of the most vivid hue, or null when there are
/// hardly any.
ui.Color? skinAccentOf(Uint8List samples) {
  if (samples.isEmpty) return null;
  final palette = extractPaletteWithFrequencies(
    img.Image.fromBytes(
      width: samples.length ~/ 4,
      height: 1,
      bytes: samples.buffer,
      bytesOffset: samples.offsetInBytes,
      numChannels: 4,
    ),
    // Every group: a skin is mostly gray, so its accent is seldom among the
    // most common colors.
    paletteSize:
        kColorBucketsAxisSize * kColorBucketsAxisSize * kColorBucketsAxisSize,
  );
  final vivid = <({double hue, double weight, ColorData color})>[];
  for (final MapEntry(key: entry, value: count) in palette.entries) {
    final rgb = entry.toColorData();
    final vividness = _vividness(rgb.r, rgb.g, rgb.b);
    vivid.add((hue: entry.hue, weight: vividness * count, color: rgb));
  }
  ui.Color? best;
  // Less than this is a stray pixel or two, not an accent.
  var bestWeight = 1.0;
  for (final center in vivid) {
    // The extractor splits one hue by lightness and chroma too: a skin's
    // shades of it count together, so one flat patch does not outweigh them.
    var weight = 0.0, red = 0.0, green = 0.0, blue = 0.0;
    for (final other in vivid) {
      final apart = (other.hue - center.hue).abs();
      if (math.min(apart, 360 - apart) > _hueReach) continue;
      weight += other.weight;
      red += other.color.r * other.weight;
      green += other.color.g * other.weight;
      blue += other.color.b * other.weight;
    }
    if (weight > bestWeight) {
      bestWeight = weight;
      best = ui.Color.from(
        alpha: 1,
        red: red / weight,
        green: green / weight,
        blue: blue / weight,
      );
    }
  }
  return best;
}
