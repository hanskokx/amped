import "package:flutter/painting.dart";

/// [color] with its hue turned by [hue] degrees, and its saturation and
/// lightness moved by -1 to 1 of the way to none or full. Alpha is kept.
int shiftColor(
  int color, {
  double hue = 0,
  double saturation = 0,
  double lightness = 0,
}) {
  if (hue == 0 && saturation == 0 && lightness == 0) return color;
  final hsl = HSLColor.fromColor(Color(color));
  double toward(double value, double by) =>
      by < 0 ? value * (1 + by) : value + (1 - value) * by;
  return hsl
      .withHue((hsl.hue + hue) % 360)
      // A gray has no hue to strengthen.
      .withSaturation(
        hsl.saturation == 0 ? 0 : toward(hsl.saturation, saturation),
      )
      .withLightness(toward(hsl.lightness, lightness))
      .toColor()
      .toARGB32();
}

/// Whether no channel of the two colors differs by more than [tolerance].
bool colorsMatch(int a, int b, int tolerance) {
  for (var shift = 0; shift < 32; shift += 8) {
    if ((((a >> shift) & 0xFF) - ((b >> shift) & 0xFF)).abs() > tolerance) {
      return false;
    }
  }
  return true;
}
