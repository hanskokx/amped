import "package:flutter/painting.dart";

/// The color [text] names, as `0xAARRGGBB`: `#1a2b3c`, `1a2b3c`, `#abc`,
/// `rgb(26, 43, 60)`, `hsl(210, 40%, 17%)` or `transparent`. Null when it is
/// none of these.
int? parseColor(String text) {
  final value = text.trim().toLowerCase();
  if (value == "transparent") return 0;
  final call = RegExp(
    r"^(rgb|hsl)\(\s*(\d+)\s*,\s*(\d+)%?\s*,\s*(\d+)%?\s*\)$",
  ).firstMatch(value);
  if (call != null) {
    final [a, b, c] = [for (var i = 2; i <= 4; i++) int.parse(call[i]!)];
    if (call[1] == "rgb") {
      if (a > 255 || b > 255 || c > 255) return null;
      return 0xFF000000 | a << 16 | b << 8 | c;
    }
    if (a > 360 || b > 100 || c > 100) return null;
    return HSLColor.fromAHSL(1, a % 360, b / 100, c / 100).toColor().toARGB32();
  }
  var hex = value.startsWith("#") ? value.substring(1) : value;
  if (hex.length == 3) hex = hex.split("").map((c) => "$c$c").join();
  if (hex.length != 6 || !RegExp(r"^[0-9a-f]+$").hasMatch(hex)) return null;
  return 0xFF000000 | int.parse(hex, radix: 16);
}
