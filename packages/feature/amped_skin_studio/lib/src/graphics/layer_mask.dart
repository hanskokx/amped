import "dart:typed_data";

import "package:flutter/foundation.dart";

import "selection.dart";

/// What hides parts of a layer or group: a gray for each pixel, black hiding
/// and white showing, and how that is used. None of the settings changes the
/// grays.
@immutable
class LayerMask {
  const LayerMask(
    this.pixels, {
    this.enabled = true,
    this.linked = true,
    this.density = 1,
    this.feather = 0,
  });

  final Uint32List pixels;

  /// Off, the mask hides nothing.
  final bool enabled;

  /// Whether moving or transforming what it masks moves it too.
  final bool linked;

  /// How strongly black hides, from 0, not at all, to 1.
  final double density;

  /// Over how many pixels its edges are softened.
  final double feather;

  LayerMask copyWith({
    Uint32List? pixels,
    bool? enabled,
    bool? linked,
    double? density,
    double? feather,
  }) => LayerMask(
    pixels ?? this.pixels,
    enabled: enabled ?? this.enabled,
    linked: linked ?? this.linked,
    density: density ?? this.density,
    feather: feather ?? this.feather,
  );

  /// How much shows at each pixel of a picture [width] by [height], from 0 to
  /// 255; null when the mask is off.
  Uint8List? shows(int width, int height) {
    if (!enabled) return null;
    var values = Uint8List.fromList([
      for (final gray in pixels) gray & 0xFF,
    ]);
    if (feather > 0) {
      values = featherValues(values, width, height, feather);
    }
    if (density < 1) {
      for (var i = 0; i < values.length; i++) {
        values[i] = 255 - ((255 - values[i]) * density).round();
      }
    }
    return values;
  }
}
