import "package:flutter/painting.dart";

import "colors.dart";

/// The type: Inter for the interface, which stands in for the
/// system font the site is set in (a Flutter view has no system fonts to
/// choose from), and JetBrains Mono for code.
abstract final class AmpedText {
  static const String package = "amped_theme";
  static const String family = "Inter";
  static const String _text = family;
  static const String _code = "JetBrainsMono";

  /// The site's text: 16 pixels, with the line height the site gives it.
  static const TextStyle base = TextStyle(
    fontFamily: _text,
    package: package,
    fontSize: 16,
    height: 1.55,
    color: AmpedColors.text,
    fontWeight: FontWeight.w400,
    decoration: TextDecoration.none,
    letterSpacing: 0,
  );

  /// [size] in the site's text, as `rem`s of its 16 pixels.
  static TextStyle rem(
    double size, {
    Color? color,
    FontWeight? weight,
    double? height,
  }) => base.copyWith(
    fontSize: size * 16,
    color: color,
    fontWeight: weight,
    height: height,
  );

  static const TextStyle button = TextStyle(
    fontFamily: _text,
    package: package,
    fontSize: 14.4,
    height: 1.55,
    color: AmpedColors.text,
    decoration: TextDecoration.none,
    letterSpacing: 0,
  );

  /// Code at [size] pixels, on lines [lineHeight] pixels tall.
  static TextStyle code({
    double size = 13,
    double? lineHeight,
    Color color = AmpedColors.text,
  }) => TextStyle(
    fontFamily: _code,
    package: package,
    fontSize: size,
    height: lineHeight == null ? 1.5 : lineHeight / size,
    color: color,
    fontWeight: FontWeight.w400,
    decoration: TextDecoration.none,
    letterSpacing: 0,
    fontFeatures: const [
      FontFeature.disable("liga"),
      FontFeature.disable("calt"),
    ],
  );
}
